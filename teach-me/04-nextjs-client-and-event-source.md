# Chapter 4: The Next.js Client — EventSource and Live UI

The server pushes framed SSE messages. This chapter follows them into the browser: how Next.js loads initial state, how [`useMatchStream`](../web/hooks/useMatchStream.ts) wraps `EventSource`, and why several non-obvious client decisions exist (generation query param, closing on `match_end`, normalizing `type` vs `event_type`).

## Server render first, stream second

[`web/app/matches/[id]/page.tsx`](../web/app/matches/[id]/page.tsx) is a **Server Component**. On each request it fetches REST data:

```typescript
const [match, { events }] = await Promise.all([
  getMatch(matchId),
  getMatchEvents(matchId),
]);
```

That means the first paint already has the timeline history and score — SSE only adds *new* rows after hydration. This split is deliberate:

| Concern | Mechanism | Why |
|---------|-----------|-----|
| Initial history | REST `GET .../events` | Works without JS; SEO-friendly |
| Live updates | SSE `GET .../stream` | Push; no polling loop |

[`web/lib/api.ts`](../web/lib/api.ts) points at `NEXT_PUBLIC_API_URL` (default `http://localhost:3001`). Server Components and the browser both use this — ensure `.env.local` exists (`cp .env.local.example .env.local`).

## Client boundary — MatchDetail

[`MatchDetail`](../web/app/matches/[id]/MatchDetail.tsx) is `"use client"`. It receives `initialMatch` and `initialEvents` as props and passes them to `useMatchStream`.

Simulation button flow (order matters — fixed after a bug):

```typescript
await startSimulation(matchId, { reset: isDemo });
if (isDemo) {
  resetForSimulation();
}
```

Server reset completes **before** the client clears state and bumps `streamGeneration`. Reversing this caused stale `Last-Event-ID` replay races.

## useMatchStream — the EventSource hook

```mermaid
sequenceDiagram
  participant Hook as useMatchStream
  participant ES as EventSource
  participant Rails as StreamsController

  Hook->>ES: new EventSource(streamUrl(id, gen))
  ES->>Rails: GET /stream?gen=N
  Rails-->>ES: retry + replay + live events
  ES->>Hook: addEventListener("goal", handleMessage)
  Hook->>Hook: appendEvent → setEvents / setMatch
```

**Named listeners.** SSE `event: goal` does not fire `onmessage` unless you listen for `"goal"`:

```typescript
EVENT_TYPES.forEach((type) => {
  source.addEventListener(type, handleMessage);
});
source.onmessage = handleMessage; // fallback
```

**Normalize payload shape.** REST sends `event_type`; SSE JSON sends `type`:

```typescript
event_type: payload.event_type ?? payload.type,
```

Without this, [`EventTimeline`](../web/components/EventTimeline.tsx) crashed on `.replace` when live events arrived.

**Deduplication.** `seenIds` ref prevents double-append when replay and live overlap.

**Close on terminal event.** When `match_end` arrives:

```typescript
if (payload.type === "match_end") {
  closeStream(); // source.close() — stops auto-reconnect
}
```

The server sends `retry: 3000`. If you leave `EventSource` open, the browser reconnects forever after the server closes — UI stuck on "Reconnecting…". Explicit `close()` is required.

**Stream generation cache bust:**

```typescript
export function streamUrl(matchId: number, generation = 0): string {
  const base = `${API_URL}/api/v1/matches/${matchId}/stream`;
  return generation > 0 ? `${base}?gen=${generation}` : base;
}
```

The `gen` query param is ignored by Rails but forces the browser to treat each rerun as a fresh connection without stale `Last-Event-ID`.

**`shouldConnect` logic:**

```typescript
function shouldConnect(match: MatchSummary, streamGeneration: number) {
  if (match.status === "finished") {
    return match.demo && streamGeneration > 0;
  }
  if (match.demo) return true;
  return match.status !== "scheduled";
}
```

Finished demo on page load does **not** open SSE until you click Start/Rerun (`streamGeneration` becomes > 0).

## UI components

| Component | File | Role |
|-----------|------|------|
| `MatchHeader` | [`components/MatchHeader.tsx`](../web/components/MatchHeader.tsx) | Score, flags, status badge |
| `EventTimeline` | [`components/EventTimeline.tsx`](../web/components/EventTimeline.tsx) | Sorted list; auto-scrolls on new `lastEventId` |
| `ConnectionStatus` | [`components/ConnectionStatus.tsx`](../web/components/ConnectionStatus.tsx) | connecting / live / reconnecting / closed |

[`EventTimeline`](../web/components/EventTimeline.tsx) uses a ref at the bottom and `scrollIntoView({ behavior: "smooth" })` when the last event id changes — small UX detail that makes simulation watchable.

## Connection state machine (client)

```text
         connect
[closed] ───────► [connecting] ──onopen──► [open]
   ▲                  │                        │
   │                  │ onerror+CONNECTING   │ match_end / closeStream
   │                  ▼                        ▼
   └──────────── [reconnecting] ◄────── [closed]
```

If `terminalRef` is set, `onerror` during reconnect is ignored — prevents the infinite reconnect loop after full time.

## What we deliberately did not use

- **`@microsoft/fetch-event-source`** — adds POST/auth features you do not need; native `EventSource` is the teaching goal.
- **Next.js Route Handlers as SSE proxy** — would buffer or complicate CORS; direct Rails URL is simpler.
- **React Server Components for live data** — RSC cannot hold an open SSE socket in the browser; client hook is required.

Chapter 5 covers how the test suite locks the server contract that this hook assumes.

## Try it out

Try each step yourself first — expand the solution only when stuck.

1. Temporarily comment out the `match_end` `closeStream()` call, rerun simulation, and observe the connection badge after full time.

   <details>
   <summary><b>Solution</b></summary>

   In [`web/hooks/useMatchStream.ts`](../web/hooks/useMatchStream.ts), comment out the `if (payload.type === "match_end")` block. Restart `npm run dev`, run demo simulation to completion.

   Expected: badge flips to **Reconnecting…** and stays there — browser honors `retry: 3000` from the server. Restore the close call afterward.

   </details>

2. Add a `console.log` in `handleMessage` and confirm which event types fire during simulation.

   <details>
   <summary><b>Solution</b></summary>

   ```typescript
   const handleMessage = (message: MessageEvent<string>) => {
     const payload = JSON.parse(message.data) as StreamEvent;
     console.log("[SSE]", payload.type, payload.id);
     appendEvent(payload);
     ...
   };
   ```

   Open DevTools → Console on `/matches/6`, start simulation. Expected: ordered log of kickoff, goals, cards, half_time, match_end with increasing ids.

   </details>

3. Break SSE intentionally by setting `NEXT_PUBLIC_API_URL=http://localhost:9999` in `.env.local` and note what the UI shows.

   <details>
   <summary><b>Solution</b></summary>

   Restart Next.js dev server (env is read at startup). Reload match page.

   Expected: page may SSR if API was up during that request, but client shows **Connection error** or failed fetch; timeline stops updating. Revert to port 3001.

   </details>

4. Add a new listener case: log `status_update` events — then verify whether the server sends any (spoiler: not yet).

   <details>
   <summary><b>Solution</b></summary>

   ```typescript
   source.addEventListener("status_update", handleMessage);
   ```

   Run simulation — no `status_update` events appear because [`MatchEventBroadcaster`](../api/app/services/match_event_broadcaster.rb) only publishes on row create; status changes are embedded in each payload's `status` field. To emit separate status events you'd extend the broadcaster in Chapter 2's service layer.

   </details>
