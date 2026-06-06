---
description: "Task list for World Cup Live Match Feed feature implementation"
---

# Tasks: World Cup Live Match Feed

**Input**: Design documents from `/specs/001-world-cup-live-feed/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/

**Tests**: SSE integration spec included (constitution mandates SSE stream contract coverage). No full TDD — tests written alongside US1 implementation.

**Organization**: Tasks grouped by user story for independent implementation and testing.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: User story label (US1–US4)
- Include exact file paths in descriptions

## Path Conventions

- **API**: `api/` (Rails 8 API-only, port 3001)
- **Web**: `web/` (Next.js 15 App Router, port 3000)

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Scaffold both applications and shared dev configuration

- [x] T001 Create root README.md with monorepo overview and link to specs/001-world-cup-live-feed/quickstart.md
- [x] T002 [P] Scaffold Rails 8 API-only application in api/ with SQLite as default database
- [x] T003 [P] Scaffold Next.js 15 App Router application in web/ with TypeScript and Tailwind CSS
- [x] T004 [P] Add root .gitignore covering api/tmp, api/log, web/.next, web/node_modules, and .env.local files
- [x] T005 [P] Configure rack-cors in api/config/initializers/cors.rb allowing http://localhost:3000 with SSE headers
- [x] T006 [P] Create web/.env.local.example with NEXT_PUBLIC_API_URL=http://localhost:3001

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Database schema, seeds, routing skeleton, and shared client — MUST complete before user stories

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [x] T007 Create teams table migration in api/db/migrate/ and Team model in api/app/models/team.rb
- [x] T008 Create matches table migration in api/db/migrate/ and Match model in api/app/models/match.rb with status enum
- [x] T009 Create match_events table migration in api/db/migrate/ and MatchEvent model in api/app/models/match_event.rb with event_type enum
- [x] T010 Add associations, validations, and indexes per data-model.md in api/app/models/team.rb, api/app/models/match.rb, and api/app/models/match_event.rb
- [x] T011 Implement Match#transition_to! status state machine in api/app/models/match.rb
- [x] T012 Create db/seeds.rb with 8 teams and 5 matches (live, scheduled, finished) per data-model.md seed table
- [x] T013 Configure api/v1 routes skeleton in api/config/routes.rb for matches, events, stream, and simulate endpoints
- [x] T014 [P] Setup RSpec with request spec helpers in api/spec/rails_helper.rb
- [x] T015 [P] Create JSON response builders for Team, Match, and MatchEvent in api/app/views/api/v1/
- [x] T016 [P] Create REST client with TypeScript types in web/lib/api.ts for match and event endpoints
- [x] T017 Run bin/rails db:migrate db:seed in api/ and verify seeded data loads without errors

**Checkpoint**: Foundation ready — user story implementation can now begin

---

## Phase 3: User Story 1 — Watch a Live Match Timeline (Priority: P1) 🎯 MVP

**Goal**: Fan opens a match page and sees a live timeline updating via SSE without page refresh

**Independent Test**: Open http://localhost:3000/matches/1, run `curl -X POST http://localhost:3001/api/v1/matches/1/simulate`, verify new events appear within 3 seconds

### Tests for User Story 1

- [x] T018 [P] [US1] Write SSE integration spec in api/spec/integration/sse_stream_spec.rb asserting headers, event format, and retry field per specs/001-world-cup-live-feed/contracts/sse-events.md
- [x] T019 [P] [US1] Write request specs for GET /api/v1/matches/:id and GET /api/v1/matches/:id/events in api/spec/requests/api/v1/matches_spec.rb

### Implementation for User Story 1

- [x] T020 [US1] Implement MatchEventCreator service with score and status side effects in api/app/services/match_event_creator.rb
- [x] T021 [P] [US1] Implement SSE wire formatter (event/data/id/retry/heartbeat) in api/app/services/sse/formatter.rb
- [x] T022 [US1] Implement MatchEventBroadcaster using ActiveSupport::Notifications in api/app/services/match_event_broadcaster.rb
- [x] T023 [US1] Implement Api::V1::MatchesController#show in api/app/controllers/api/v1/matches_controller.rb
- [x] T024 [US1] Implement Api::V1::MatchEventsController#index with optional since_id filter in api/app/controllers/api/v1/match_events_controller.rb
- [x] T025 [US1] Implement Api::V1::StreamsController with ActionController::Live, Last-Event-ID replay, and heartbeats in api/app/controllers/api/v1/streams_controller.rb
- [x] T026 [US1] Implement MatchSimulator service emitting realistic event sequences in api/app/services/match_simulator.rb
- [x] T027 [US1] Implement SimulateMatchJob in api/app/jobs/simulate_match_job.rb with :async adapter configured in api/config/environments/development.rb
- [x] T028 [US1] Implement Api::V1::SimulationsController#create in api/app/controllers/api/v1/simulations_controller.rb
- [x] T029 [P] [US1] Create EventIcon component mapping event types to icons in web/components/EventIcon.tsx
- [x] T030 [P] [US1] Create MatchHeader component showing teams, score, status, and minute in web/components/MatchHeader.tsx
- [x] T031 [US1] Create EventTimeline component rendering chronological events in web/components/EventTimeline.tsx
- [x] T032 [US1] Implement useMatchStream hook wrapping native EventSource in web/hooks/useMatchStream.ts
- [x] T033 [US1] Create match detail page fetching REST state then connecting SSE in web/app/matches/[id]/page.tsx
- [x] T034 [US1] Add base layout and typography in web/app/layout.tsx for match timeline UI

**Checkpoint**: User Story 1 fully functional — MVP demo ready

---

## Phase 4: User Story 2 — Browse Available Matches (Priority: P2)

**Goal**: Fan lands on home page and sees matches grouped by live, upcoming, and finished status

**Independent Test**: Open http://localhost:3000, verify at least one match per status group, click a live match and navigate to its timeline

### Tests for User Story 2

- [x] T035 [P] [US2] Write request spec for GET /api/v1/matches grouped by status in api/spec/requests/api/v1/matches_index_spec.rb

### Implementation for User Story 2

- [x] T036 [US2] Implement Api::V1::MatchesController#index returning live, scheduled, and finished arrays in api/app/controllers/api/v1/matches_controller.rb
- [x] T037 [P] [US2] Create MatchCard component showing teams, score, status, and stage in web/components/MatchCard.tsx
- [x] T038 [US2] Implement home page with grouped match sections in web/app/page.tsx
- [x] T039 [US2] Add listMatches function and wire MatchCard navigation to /matches/[id] in web/lib/api.ts and web/components/MatchCard.tsx

**Checkpoint**: User Stories 1 and 2 both work independently

---

## Phase 5: User Story 3 — Reconnect After Connection Loss (Priority: P3)

**Goal**: Fan sees reconnecting indicator during outage; timeline catches up automatically on restore

**Independent Test**: Open live match, stop Rails server, observe reconnecting state, restart server, verify missed events appear without manual refresh

### Tests for User Story 3

- [x] T040 [P] [US3] Add Last-Event-ID replay and no-duplicate assertions to api/spec/integration/sse_stream_spec.rb

### Implementation for User Story 3

- [x] T041 [P] [US3] Create ConnectionStatus component showing connecting/open/reconnecting/closed/error states in web/components/ConnectionStatus.tsx
- [x] T042 [US3] Extend useMatchStream hook with connectionState and EventSource readyState mapping in web/hooks/useMatchStream.ts
- [x] T043 [US3] Integrate ConnectionStatus into match detail page in web/app/matches/[id]/page.tsx
- [x] T044 [US3] Handle finished-match terminal stream (match_end closes EventSource, REST-only timeline) in web/hooks/useMatchStream.ts

**Checkpoint**: Reconnection UX complete and independently testable

---

## Phase 6: User Story 4 — Learn How SSE Works (Priority: P4)

**Goal**: Developer reads educational content explaining SSE and why it fits live sports updates

**Independent Test**: Navigate to http://localhost:3000/learn and verify SSE lifecycle, named events, reconnection, and transport comparison content

### Implementation for User Story 4

- [x] T045 [P] [US4] Create learn page with SSE connection lifecycle explanation in web/app/learn/page.tsx
- [x] T046 [US4] Add SSE vs polling vs WebSockets comparison section with project-specific examples in web/app/learn/page.tsx
- [x] T047 [US4] Add navigation link to /learn in web/app/layout.tsx

**Checkpoint**: All four user stories independently functional

---

## Phase 7: Polish & Cross-Cutting Concerns

**Purpose**: Seed completeness, documentation, and educational comments

- [x] T048 [P] Expand api/db/seeds.rb with full event history for finished match (Germany vs Spain) per data-model.md
- [x] T049 [P] Add educational comments explaining SSE choices in api/app/controllers/api/v1/streams_controller.rb and web/hooks/useMatchStream.ts
- [x] T050 Update root README.md with architecture diagram and dev commands matching specs/001-world-cup-live-feed/quickstart.md
- [x] T051 Validate full quickstart flow end-to-end per specs/001-world-cup-live-feed/quickstart.md (both servers, curl SSE, simulate, browser)

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies — start immediately
- **Foundational (Phase 2)**: Depends on Phase 1 — **BLOCKS all user stories**
- **User Stories (Phases 3–6)**: All depend on Phase 2 completion
- **Polish (Phase 7)**: Depends on desired user stories being complete (minimum US1 for MVP demo)

### User Story Dependencies

- **US1 (P1)**: Starts after Phase 2 — no dependency on other stories
- **US2 (P2)**: Starts after Phase 2 — uses US1 match detail page as navigation target but list API is independent
- **US3 (P3)**: Starts after US1 — extends useMatchStream and StreamsController replay (already built in US1)
- **US4 (P4)**: Starts after Phase 2 — fully independent static content

### Within Each User Story

- Tests before or alongside implementation (SSE spec validates US1 contract)
- API services before controllers
- Controllers before frontend integration
- Components before page composition

### Parallel Opportunities

- **Phase 1**: T002, T003, T004, T005, T006 all parallel after T001
- **Phase 2**: T014, T015, T016 parallel after T010; T007–T009 sequential (migrations order)
- **Phase 3**: T018+T019 parallel; T021+T029+T030 parallel; API track (T020–T028) parallel with FE components (T029–T031) until T032 integration
- **Phase 4**: T035 parallel with T037; T036 before T038
- **Phase 5**: T040 parallel with T041
- **Phase 6**: T045 parallel with any other story
- **Phase 7**: T048, T049 parallel

---

## Parallel Example: User Story 1

```bash
# Tests in parallel:
T018: api/spec/integration/sse_stream_spec.rb
T019: api/spec/requests/api/v1/matches_spec.rb

# Backend services in parallel (after T020):
T021: api/app/services/sse/formatter.rb
T022: api/app/services/match_event_broadcaster.rb

# Frontend components in parallel (before page integration):
T029: web/components/EventIcon.tsx
T030: web/components/MatchHeader.tsx
T031: web/components/EventTimeline.tsx
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup (T001–T006)
2. Complete Phase 2: Foundational (T007–T017)
3. Complete Phase 3: User Story 1 (T018–T034)
4. **STOP and VALIDATE**: Simulate match, verify SSE timeline updates
5. Demo — this satisfies FR-001 through FR-010 core path

### Incremental Delivery

1. Setup + Foundational → schema and seeds ready
2. US1 → live SSE timeline → **MVP demo**
3. US2 → match list and navigation
4. US3 → reconnection UX polish
5. US4 → educational /learn page
6. Polish → seeds, docs, quickstart validation

### Suggested MVP Scope

**Tasks T001–T034** (34 tasks) deliver the complete P1 user story and constitution-compliant SSE integration test.

---

## Notes

- API runs on port 3001, web on port 3000 — never proxy SSE through Next.js in dev
- Use `curl -N` to debug SSE streams independently of the browser
- SimulateMatchJob requires Active Job :async adapter in development
- Stop at any checkpoint to validate story independently before continuing
