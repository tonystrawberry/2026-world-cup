# Chapter 1: What This Repo Is and How It Fits Together

You cloned a monorepo whose entire purpose is to teach **Server-Sent Events (SSE)** through a World Cup live match dashboard. The README calls it educational first, production second — and that ordering matters when you read the code. Nothing here exists because FIFA paid for it; it exists because SSE is easier to understand when you can *watch* goals arrive on a timeline without refreshing the page.

This chapter gives you the mental model you need before opening any controller. Later chapters walk the production path file by file.

## The three ideas you must hold in your head

**1. Two apps, one experience.** The repo is split into `api/` (Rails 8, port **3001**) and `web/` (Next.js 16, port **3000**). They are separate processes. The browser talks to Next.js for HTML, then talks *directly* to Rails for JSON and SSE. Next.js never proxies the event stream in development — that is intentional, because proxies often buffer SSE and kill the lesson.

**2. REST for state, SSE for live updates.** When you open a match page, Next.js server-renders with REST: `GET /api/v1/matches/:id` and `GET /api/v1/matches/:id/events`. After hydration, the client opens `EventSource` to `GET /api/v1/matches/:id/stream` and receives push updates. Polling would work for a scoreboard; this repo chose SSE because the push direction matches the domain (server knows when a goal happens).

**3. Simulated matches, real transport.** There is no external sports API. `MatchSimulator` in [`api/app/services/match_simulator.rb`](../api/app/services/match_simulator.rb) emits scripted events every two seconds via `SimulateMatchJob`. The wire protocol and client behaviour are the same as a real feed would be.

| Approach | Direction | Used here? |
|----------|-----------|------------|
| REST polling | Client pulls repeatedly | No (only for initial page load) |
| SSE | Server pushes over HTTP | Yes — primary live path |
| WebSockets | Bidirectional | No — constitution forbids for v1 |

## Repo layout (what lives where)

```text
2026-world-cup/
├── api/                 # Rails 8 API-only — models, SSE, simulation
│   ├── app/
│   │   ├── controllers/api/v1/
│   │   ├── models/
│   │   ├── services/    # domain logic + SSE formatting
│   │   └── jobs/
│   ├── config/routes.rb
│   └── spec/            # RSpec — stream contract tests live here
├── web/                 # Next.js App Router
│   ├── app/             # pages (/, /matches/[id], /learn)
│   ├── components/
│   ├── hooks/useMatchStream.ts   # EventSource wrapper
│   └── lib/api.ts       # REST client + streamUrl()
├── specs/               # Spec Kit design docs (not runtime)
└── teach-me/            # you are here
```

Design contracts worth bookmarking: [`specs/001-world-cup-live-feed/contracts/sse-events.md`](../specs/001-world-cup-live-feed/contracts/sse-events.md) documents the exact SSE wire format this code implements.

## What happens when you run the demo

Start both apps as documented in [`README.md`](../README.md):

```bash
# Terminal 1 — API on 3001
cd api && bundle install && bin/rails db:setup && bin/rails server -p 3001

# Terminal 2 — Web on 3000
cd web && npm install && cp .env.local.example .env.local && npm run dev
```

Open `http://localhost:3000`, click **Try the SSE Demo** (Japan vs South Korea, `demo: true` in seeds), then **Start simulation**. Below is the control flow — note the *two* HTTP connections from the browser.

```mermaid
sequenceDiagram
  participant Browser
  participant Next as web/app/matches/[id]/page.tsx
  participant Rails as api/ port 3001
  participant Job as SimulateMatchJob

  Browser->>Next: GET /matches/6
  Next->>Rails: GET /api/v1/matches/6
  Next->>Rails: GET /api/v1/matches/6/events
  Next-->>Browser: HTML + initial state

  Browser->>Rails: EventSource GET /api/v1/matches/6/stream
  Note over Browser,Rails: long-lived SSE connection

  Browser->>Rails: POST /api/v1/matches/6/simulate
  Rails->>Job: perform_later
  loop every ~2s
    Job->>Rails: MatchEventCreator.call
    Rails-->>Browser: SSE event: goal / card / ...
  end
  Rails-->>Browser: SSE event: match_end
```

**Step-by-step for the first goal after simulation starts:**

| Step | Where | What happens |
|------|-------|--------------|
| 1 | [`SimulationsController#create`](../api/app/controllers/api/v1/simulations_controller.rb) | Demo match resets via `MatchSimulationReset`, job enqueued |
| 2 | [`SimulateMatchJob`](../api/app/jobs/simulate_match_job.rb) | Calls `MatchSimulator.run` on a background thread |
| 3 | [`MatchEventCreator`](../api/app/services/match_event_creator.rb) | Persists row in `match_events`, updates score/status |
| 4 | [`MatchEventBroadcaster`](../api/app/services/match_event_broadcaster.rb) | Publishes payload to `MatchStreamRegistry` |
| 5 | [`StreamsController#show`](../api/app/controllers/api/v1/streams_controller.rb) | Writes `event: goal\ndata: {...}\n\n` to open stream |
| 6 | [`useMatchStream`](../web/hooks/useMatchStream.ts) | `appendEvent` updates React state; timeline re-renders |

Environment quirk (first mention only): the web app reads `NEXT_PUBLIC_API_URL` from `web/.env.local` (default `http://localhost:3001`). If SSE silently fails, this variable is the first thing to check.

## Routes at a glance

All production API routes are in [`api/config/routes.rb`](../api/config/routes.rb):

```ruby
namespace :api do
  namespace :v1 do
    resources :matches, only: %i[index show] do
      resources :events, only: [:index], controller: "match_events"
      resource :stream, only: [:show], controller: "streams"
      resource :simulate, only: [:create], controller: "simulations"
    end
  end
end
```

That yields `/api/v1/matches/:match_id/stream` for SSE — nested under `matches`, not a top-level `/stream`.

## Why this shape?

**Monorepo with separate apps** keeps the Rails developer and the React developer in familiar tooling while forcing an explicit HTTP boundary — the same boundary you would have in production behind a CDN and an API gateway.

**SQLite** keeps clone-and-run friction near zero. PostgreSQL would work with a `database.yml` swap; the SSE path does not care.

**No Action Cable** — WebSockets would add connection upgrade semantics, channel subscriptions, and a second protocol to explain. SSE reuses normal HTTP, which is the point of the exercise.

Chapter 2 walks the Rails side: models, `MatchEventCreator`, and the REST endpoints that hydrate the page before SSE takes over.

## Try it out

Try each step yourself first — expand the solution only when stuck.

1. With both servers running, find the demo match id without opening the database.

   <details>
   <summary><b>Solution</b></summary>

   ```bash
   curl -s http://localhost:3001/api/v1/matches -H "Accept: application/json" | ruby -rjson -e 'p JSON.parse(STDIN.read)["demo"]["id"]'
   ```

   You should see an integer (often `6` after a fresh `db:seed`). The `"demo"` key is separate from `live` / `scheduled` / `finished` — demo matches are excluded from those lists in [`MatchesController#index`](../api/app/controllers/api/v1/matches_controller.rb).

   This teaches that the API treats the demo match as a first-class teaching entry point, not just another row in `scheduled`.

   </details>

2. Hit the health check and confirm the API process is the one on port 3001.

   <details>
   <summary><b>Solution</b></summary>

   ```bash
   curl -s http://localhost:3001/up
   ```

   Expected: HTTP 200 with a green body (Rails health check). If this fails, Next.js may still render pages but every `fetch` from `web/lib/api.ts` will fail.

   </details>

3. Open the SSE stream in a terminal (replace `6` with your demo id) and describe the first two lines you see.

   <details>
   <summary><b>Solution</b></summary>

   ```bash
   curl -N -H "Accept: text/event-stream" http://localhost:3001/api/v1/matches/6/stream | head -n 5
   ```

   Expected first lines:

   ```text
   retry: 3000

   ```

   That `retry:` line is emitted by [`Sse::Formatter.retry_ms`](../api/app/services/sse/formatter.rb) and tells the browser how long to wait before reconnecting — a detail that becomes important in Chapter 4.

   </details>

4. Skim [`specs/001-world-cup-live-feed/contracts/sse-events.md`](../specs/001-world-cup-live-feed/contracts/sse-events.md) and list the eight named event types the stream uses.

   <details>
   <summary><b>Solution</b></summary>

   `kickoff`, `goal`, `yellow_card`, `red_card`, `substitution`, `half_time`, `full_time`, `match_end`.

   The client registers a listener for each in [`useMatchStream.ts`](../web/hooks/useMatchStream.ts) (`EVENT_TYPES` constant). A mismatch between server event name and client listener name means silent drops.

   </details>
