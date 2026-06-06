# Implementation Plan: World Cup Live Match Feed

**Branch**: `001-world-cup-live-feed` | **Date**: 2026-06-06 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/001-world-cup-live-feed/spec.md`

## Summary

Build an educational World Cup live match dashboard that teaches Server-Sent Events end-to-end. A **Rails 8 API-only** backend stores seeded matches and events, simulates live play via background jobs, and streams updates over SSE. A **Next.js** frontend displays a match list and live timeline using native `EventSource`. MVP delivers P1 (one live match timeline) with REST for initial state and SSE for real-time push; P2–P4 ship incrementally.

## Technical Context

**Language/Version**: Ruby 3.3+ (Rails 8), TypeScript 5.x (Next.js 15)

**Primary Dependencies**:
- API: Rails 8 API-only, `rack-cors`, `jbuilder` or `jsonapi-serializer`, Active Job (`:async` adapter for dev)
- Web: Next.js 15 App Router, React 19, Tailwind CSS

**Storage**: SQLite (development); PostgreSQL-compatible schema for future production

**Testing**: RSpec + request/integration specs (API); Jest + React Testing Library (web)

**Target Platform**: Local development (macOS/Linux); browser-based UI (Chrome/Firefox/Safari)

**Project Type**: Web application — separate API and frontend monorepo

**Performance Goals**: Events visible within 3 seconds of generation (SC-001); home page load < 2s (SC-005)

**Constraints**: SSE-only for live feed (no polling/WebSocket primary path); no auth in v1; simulated data only

**Scale/Scope**: 5 seeded matches, single Rails process, demo/educational traffic

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Status | Evidence |
|-----------|--------|----------|
| I. SSE-First | ✅ PASS | Primary feed via `GET /matches/:id/stream`; REST only for queries/history |
| II. Educational Clarity | ✅ PASS | Explicit SSE framing in Rails; `useMatchStream` hook; `/learn` page in P4 |
| III. API / Frontend Separation | ✅ PASS | `api/` and `web/` directories; CORS; no server-side rendering of SSE |
| IV. Simulated Data | ✅ PASS | `MatchSimulator` + seeds; no external sports API |
| V. Simplicity | ✅ PASS | P1 = one match + one stream + timeline; incremental P2–P4 |

**Post-design re-check**: All gates pass. No complexity tracking entries required.

## Project Structure

### Documentation (this feature)

```text
specs/001-world-cup-live-feed/
├── plan.md              # This file
├── research.md          # Phase 0 — technology decisions
├── data-model.md        # Phase 1 — entities and state machine
├── quickstart.md        # Phase 1 — dev setup guide
├── contracts/
│   ├── openapi.yaml     # REST API contract
│   └── sse-events.md    # SSE wire format contract
└── tasks.md             # Phase 2 (/speckit-tasks — not yet created)
```

### Source Code (repository root)

```text
api/                              # Rails 8 API-only
├── app/
│   ├── controllers/
│   │   └── api/v1/
│   │       ├── matches_controller.rb
│   │       ├── match_events_controller.rb
│   │       ├── streams_controller.rb      # ActionController::Live SSE
│   │       └── simulations_controller.rb  # POST simulate (dev)
│   ├── models/
│   │   ├── team.rb
│   │   ├── match.rb
│   │   └── match_event.rb
│   ├── services/
│   │   ├── match_simulator.rb
│   │   ├── match_event_broadcaster.rb
│   │   └── sse/formatter.rb               # event:/data:/id: framing
│   └── jobs/
│       └── simulate_match_job.rb
├── config/
│   ├── routes.rb
│   └── initializers/cors.rb
├── db/
│   ├── migrate/
│   └── seeds.rb
└── spec/
    ├── requests/
    └── integration/sse_stream_spec.rb

web/                              # Next.js 15
├── app/
│   ├── page.tsx                  # Match list (P2)
│   ├── matches/[id]/page.tsx     # Live timeline (P1)
│   └── learn/page.tsx            # SSE education (P4)
├── components/
│   ├── MatchCard.tsx
│   ├── MatchHeader.tsx
│   ├── EventTimeline.tsx
│   ├── ConnectionStatus.tsx      # Reconnecting indicator (P3)
│   └── EventIcon.tsx
├── hooks/
│   └── useMatchStream.ts         # EventSource wrapper
├── lib/
│   └── api.ts                    # REST client
└── __tests__/
```

**Structure Decision**: Option 2 web application layout (`api/` + `web/`) per constitution. Monorepo keeps both apps in one repo for the educational project; no shared package needed in v1.

## Architecture

```text
┌─────────────────────┐         REST (JSON)          ┌─────────────────────┐
│   Next.js (web)     │ ◄──────────────────────────► │  Rails API (api)    │
│   port 3000         │                              │  port 3001          │
│                     │         SSE (text/event-     │                     │
│   EventSource ──────┼──────── stream) ────────────►│  StreamsController  │
│   useMatchStream    │                              │  (ActionController::│
│                     │                              │   Live)             │
└─────────────────────┘                              └──────────┬──────────┘
                                                                │
                                                     ActiveSupport::Notifications
                                                     ("match_event.created")
                                                                │
                                                     ┌──────────▼──────────┐
                                                     │  MatchSimulator     │
                                                     │  (SimulateMatchJob) │
                                                     └──────────┬──────────┘
                                                                │
                                                     ┌──────────▼──────────┐
                                                     │  SQLite             │
                                                     │  teams, matches,    │
                                                     │  match_events       │
                                                     └─────────────────────┘
```

## Implementation Phases (maps to user stories)

### Phase A — P1 MVP: Live Timeline (core SSE)

1. Scaffold Rails API with models, migrations, seeds (1 live match with history)
2. Implement REST: `GET /matches/:id`, `GET /matches/:id/events`
3. Implement `StreamsController` with SSE formatting, replay, heartbeats
4. Implement `MatchSimulator` + job + `POST /simulate`
5. Scaffold Next.js with match detail page, timeline, `useMatchStream`
6. SSE integration test + hook unit test

**Deliverable**: Open `/matches/1`, trigger simulate, see live events.

### Phase B — P2: Match List

1. `GET /matches` endpoint (grouped by status)
2. Home page with `MatchCard` components
3. Navigation to match detail

### Phase C — P3: Reconnection UX

1. `ConnectionStatus` component driven by EventSource `readyState`
2. Verify `Last-Event-ID` replay in integration spec
3. "Reconnecting…" / "Connected" / "Offline" states

### Phase D — P4: Learn Page

1. Static `/learn` route with SSE vs polling vs WebSocket comparison
2. Code snippets linking to actual project files

## Key Design Decisions

See [research.md](./research.md) for full rationale. Highlights:

- **SQLite** for zero-friction dev setup
- **ActionController::Live** for explicit SSE wire format (educational)
- **ActiveSupport::Notifications** for in-process fan-out to SSE clients
- **Last-Event-ID replay** for reconnect (browser-native SSE feature)
- **Direct API URL** in dev to avoid SSE proxy buffering

## Complexity Tracking

> No constitution violations. Table intentionally empty.

| Violation | Why Needed | Simpler Alternative Rejected Because |
|-----------|------------|-------------------------------------|
| — | — | — |

## Generated Artifacts

| Artifact | Path | Status |
|----------|------|--------|
| Research | [research.md](./research.md) | ✅ Complete |
| Data Model | [data-model.md](./data-model.md) | ✅ Complete |
| REST Contract | [contracts/openapi.yaml](./contracts/openapi.yaml) | ✅ Complete |
| SSE Contract | [contracts/sse-events.md](./contracts/sse-events.md) | ✅ Complete |
| Quickstart | [quickstart.md](./quickstart.md) | ✅ Complete |

**Next command**: `/speckit-tasks` to generate dependency-ordered `tasks.md`
