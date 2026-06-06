# 2026 World Cup Live Feed

Educational monorepo demonstrating **Server-Sent Events (SSE)** with a live World Cup match dashboard.

## Architecture

```text
web/ (Next.js :3000)  ──REST JSON──►  api/ (Rails :3001)
       EventSource  ──SSE stream──►   StreamsController
                                            │
                                   MatchSimulator (job)
                                            │
                                        SQLite
```

## Stack

| Layer | Tech |
|-------|------|
| API | Rails 8 API-only, ActionController::Live, SQLite |
| Web | Next.js 16, React, TypeScript, Tailwind CSS |
| Real-time | Server-Sent Events (native `EventSource`) |

## Prerequisites

- Ruby 3.3+ and Bundler
- Node.js 20+ and npm
- Git

## Quick start

```bash
# API
cd api
bundle install
bin/rails db:setup
bin/rails server -p 3001

# Web (new terminal)
cd web
npm install
cp .env.local.example .env.local
npm run dev
```

Open **http://localhost:3000** for the match list.

Find the demo match id (seed order may vary):

```bash
curl -s http://localhost:3001/api/v1/matches -H "Accept: application/json" \
  | ruby -rjson -e 'p JSON.parse(STDIN.read)["demo"]["id"]'
```

Use that id below as `<id>` — or open the **SSE Demo** card (Japan vs South Korea) from the home page.

### Try the live feed

1. Open **http://localhost:3000** — match list (live, upcoming, finished)
2. Click the **SSE Demo** match or **Brazil vs France** (live)
3. Timeline shows seeded events; score at the top
4. Trigger simulation:
   ```bash
   curl -X POST http://localhost:3001/api/v1/matches/<id>/simulate
   ```
5. Watch new events appear within ~2 seconds (no refresh)

### Debug SSE directly

```bash
curl -N -H "Accept: text/event-stream" \
  http://localhost:3001/api/v1/matches/<id>/stream
```

Expected output:

```text
retry: 3000

event: kickoff
id: 1
data: {"type":"kickoff",...}
```

Press Ctrl+C to stop.

### Test reconnection

1. Open a match page in the browser
2. Stop the Rails server (`Ctrl+C`)
3. Observe the **Reconnecting…** indicator
4. Restart the Rails server
5. Timeline catches up with missed events automatically

### Key URLs

| URL | Purpose |
|-----|---------|
| http://localhost:3000 | Match list (Next.js) |
| http://localhost:3000/matches/\<id\> | Live timeline |
| http://localhost:3000/learn | In-app SSE overview |
| http://localhost:3001/api/v1/matches | REST API |
| http://localhost:3001/api/v1/matches/\<id\>/stream | SSE stream |

### Troubleshooting

| Problem | Fix |
|---------|-----|
| SSE events not appearing in browser | Confirm `NEXT_PUBLIC_API_URL` in `web/.env.local` points to port 3001; check CORS |
| Stream stalls | Heartbeat every 15s should prevent idle timeout; check proxy buffering |
| Empty timeline on finished match | REST `GET /matches/:id/events` should return full history |
| Simulation not running | Check Rails logs; dev uses Active Job `:async` adapter (same Puma process) |

## SSE event stream contract

**Endpoint**: `GET /api/v1/matches/:id/stream`  
**Content-Type**: `text/event-stream; charset=utf-8`

### Request headers (client → server)

| Header | When | Purpose |
|--------|------|---------|
| `Accept` | Always | `text/event-stream` |
| `Last-Event-ID` | Reconnect | Browser sends automatically; server replays events with `id > Last-Event-ID` |

### Response headers (server → client)

```http
Content-Type: text/event-stream; charset=utf-8
Cache-Control: no-cache, no-transform
Connection: keep-alive
X-Accel-Buffering: no
Access-Control-Allow-Origin: http://localhost:3000
```

### Wire format

Each SSE message follows the [WHATWG SSE spec](https://html.spec.whatwg.org/multipage/server-sent-events.html):

```text
event: <event_type>
id: <match_event.id>
data: <JSON payload>

```

- Blank line (`\n\n`) terminates each message
- Heartbeat (every 15s): `: keepalive\n\n` (comment line, ignored by client)

Sent once at stream start:

```text
retry: 3000

```

Client reconnects after 3 seconds on connection drop.

### Named events

| SSE `event:` | When emitted | JSON `type` field |
|--------------|--------------|-------------------|
| `kickoff` | Match starts | `kickoff` |
| `goal` | Goal scored | `goal` |
| `yellow_card` | Booking | `yellow_card` |
| `red_card` | Sending off | `red_card` |
| `substitution` | Player sub | `substitution` |
| `half_time` | Half-time whistle | `half_time` |
| `full_time` | 90 min whistle | `full_time` |
| `match_end` | Final whistle; stream closes after this event | `match_end` |
| `score_update` | After any score change | `score_update` |
| `status_update` | Match status transition | `status_update` |

### JSON payload (`data:` field)

Match event (goal, cards, etc.):

```json
{
  "type": "goal",
  "id": 42,
  "minute": 67,
  "sequence": 8,
  "team": { "id": 1, "name": "Brazil", "country_code": "BRA", "flag_emoji": "🇧🇷" },
  "player_name": "Vinícius Jr.",
  "description": "GOAL! Vinícius Jr. scores for Brazil",
  "home_score": 2,
  "away_score": 1
}
```

Match end (terminal):

```json
{
  "type": "match_end",
  "home_score": 3,
  "away_score": 1,
  "status": "finished"
}
```

After `match_end`, the server closes the stream.

### Connection lifecycle by match status

| Match status | Stream behavior |
|--------------|-----------------|
| `scheduled` | Stream opens, sends `retry: 3000`, heartbeats until kickoff |
| `live` | Replay missed events (if `Last-Event-ID`), then live events |
| `half_time` | Replay + live; may receive `status_update` |
| `finished` | Replay all events if needed, send `match_end`, close stream |

### Replay on connect

1. Client connects (or reconnects with `Last-Event-ID: N`)
2. Server queries events with `id > N`, ordered by id
3. Server emits each as an SSE message in order
4. Server subscribes to live notifications for new events
5. If match is already `finished` after replay, emit `match_end` and close

### Example stream (abbreviated)

```text
retry: 3000

event: kickoff
id: 1
data: {"type":"kickoff","id":1,"minute":0,"sequence":1,"description":"Kickoff!","home_score":0,"away_score":0}

event: goal
id: 5
data: {"type":"goal","id":5,"minute":23,"sequence":2,"home_score":1,"away_score":0}

: keepalive

event: match_end
id: 12
data: {"type":"match_end","home_score":2,"away_score":1,"status":"finished"}
```

### Frontend integration

```typescript
const es = new EventSource(`${API_URL}/api/v1/matches/${id}/stream`);

es.addEventListener("goal", (e: MessageEvent) => {
  const event = JSON.parse(e.data);
  // append to timeline
});

es.addEventListener("match_end", () => {
  es.close();
});

es.onerror = () => {
  // EventSource auto-reconnects; show "Reconnecting…" UI
};
```

## Learn the codebase

Chapter-by-chapter walkthrough in [`teach-me/`](teach-me/):

1. [Basics & architecture](teach-me/01-basics-and-architecture.md)
2. [Rails API & data model](teach-me/02-rails-api-and-data-model.md)
3. [SSE stream on the server](teach-me/03-sse-stream-on-the-server.md)
4. [Next.js client & EventSource](teach-me/04-nextjs-client-and-event-source.md)
5. [Testing](teach-me/05-testing.md)
6. [Running locally & deployment](teach-me/06-running-locally-and-deployment.md)

In-app overview: **http://localhost:3000/learn**

## Tests

```bash
cd api && bundle exec rspec
cd web && npm run build
```
