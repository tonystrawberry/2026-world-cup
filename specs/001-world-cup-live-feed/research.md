# Research: World Cup Live Match Feed

**Phase 0 output** | **Date**: 2026-06-06

## R-001: Database for MVP

**Decision**: SQLite for development; PostgreSQL optional for production deployment.

**Rationale**: Single-developer educational project with seeded data and no concurrent writes beyond simulation jobs. SQLite keeps setup friction near zero (`rails db:setup` just works). PostgreSQL remains a drop-in swap via `database.yml` if needed later.

**Alternatives considered**:
- PostgreSQL only — rejected for MVP; adds Docker/setup overhead without teaching SSE
- In-memory only — rejected; loses persistence for finished matches and reconnect replay

---

## R-002: Rails SSE Implementation

**Decision**: `ActionController::Live` with `content_type: "text/event-stream"` and manual SSE framing (`event:`, `data:`, `id:`, blank line).

**Rationale**: Native Rails, no Action Cable (constitution forbids for v1 primary feed). `ActionController::Live` is the standard pattern for long-lived HTTP responses in Rails API mode. Explicit framing teaches the SSE wire format.

**Alternatives considered**:
- Action Cable — rejected; WebSocket-based, constitution mandates SSE
- `response.stream` via Rack hijack without Live — rejected; Live is better documented and testable
- Third-party gem (`sse-rails`) — rejected; YAGNI; ~10 lines of formatting code is educational

**Implementation notes**:
- Disable buffering in dev proxy (Next.js rewrites or direct API URL)
- Set headers: `Content-Type: text/event-stream`, `Cache-Control: no-cache`, `Connection: keep-alive`
- Send heartbeat comment (`: keepalive\n\n`) every 15s to prevent idle timeouts

---

## R-003: Broadcasting Events to Multiple SSE Clients

**Decision**: In-process pub/sub via `ActiveSupport::Notifications` instrumented as `match_event.created` with match_id in payload; SSE controller subscribes in a thread-safe loop.

**Rationale**: MVP scale is single Rails process, handful of demo users. No Redis dependency. Notifications API is built into Rails and easy to read.

**Alternatives considered**:
- Redis pub/sub — rejected for v1; operational complexity not justified
- Database polling inside SSE loop — rejected; violates SSE-first spirit and adds latency
- Solid Cable — rejected; WebSocket

---

## R-004: Reconnection and Missed Events (FR-009, FR-010)

**Decision**: SSE `id` field set to `MatchEvent` primary key. On connect, if `Last-Event-ID` header present, replay events with `id > last_event_id` before subscribing to live stream. Client uses native `EventSource` auto-reconnect.

**Rationale**: Browser `EventSource` automatically sends `Last-Event-ID` on reconnect — core SSE teaching moment. Server-side replay from DB satisfies SC-003 without custom reconnect logic on the client.

**Alternatives considered**:
- Client-only: re-fetch REST `/events?since=` on `error` event — viable fallback, used alongside for finished matches
- Server-Sent Events with `retry:` field — will set `retry: 3000` to hint reconnect interval

---

## R-005: Match Simulation

**Decision**: `MatchSimulator` service invoked by `SimulateMatchJob` (Active Job, `:async` adapter in dev). Dev trigger via `POST /api/v1/matches/:id/simulate`. Seeds include one pre-live match ready to simulate.

**Rationale**: Constitution requires simulated data. Background job emits events at realistic intervals (goal ~every 3–8 min simulated time compressed to seconds for demo). Job updates match status transitions (scheduled → live → half_time → live → finished).

**Alternatives considered**:
- Rake task only — rejected; no live demo without manual re-run
- Cron — rejected; not interactive enough for learning

---

## R-006: Next.js SSE Client

**Decision**: Native browser `EventSource` wrapped in a custom React hook `useMatchStream(matchId)`. Initial page load fetches match + events via REST; `EventSource` connects only for `live` or `half_time` matches.

**Rationale**: Constitution says native EventSource or thin wrapper. Hook handles connection state (`connecting`, `open`, `reconnecting`, `closed`, `error`) for P3 UI indicator. No `@microsoft/fetch-event-source` unless CORS/auth requires POST — not needed here.

**Alternatives considered**:
- React Server Components streaming — rejected; teaches Next streaming, not SSE from Rails API
- SWR polling fallback — rejected for primary path; may document on `/learn` only

---

## R-007: CORS and Local Development

**Decision**: `rack-cors` gem allowing `http://localhost:3000` (Next.js default). API on port 3001. Next.js env `NEXT_PUBLIC_API_URL=http://localhost:3001`.

**Rationale**: Separate apps per constitution. EventSource requires CORS headers on SSE endpoint (`Access-Control-Allow-Origin`). Direct API URL in dev avoids proxy buffering issues with SSE.

**Alternatives considered**:
- Next.js rewrite proxy — rejected; some proxies buffer SSE; direct connection is more reliable for teaching

---

## R-008: Testing Strategy

**Decision**:
- **API**: RSpec request specs for REST; integration spec using `Net::HTTP` or `curl`-style streaming read for SSE contract (headers, event format, replay)
- **Frontend**: Jest + React Testing Library for timeline rendering; mock `EventSource` for hook tests

**Rationale**: Constitution mandates integration tests for SSE stream contract. Unit tests alone won't catch framing errors.

---

## R-009: API Versioning and Format

**Decision**: JSON API under `/api/v1/`. SSE events carry JSON in `data:` field. Event type duplicated in SSE `event:` field and JSON `type` property for clarity.

**Rationale**: Version prefix allows future breaking changes. Named SSE events (`event: goal`) teach the spec's event-type feature.
