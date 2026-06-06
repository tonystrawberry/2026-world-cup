# Feature Specification: World Cup Live Match Feed

**Feature Branch**: `001-world-cup-live-feed`

**Created**: 2026-06-06

**Status**: Draft

**Input**: User description: "World Cup live feed — educational project teaching Server-Sent Events via a live match dashboard. Rails API streams match events (goals, cards, substitutions, phase changes) to a Next.js frontend timeline. Simulated match data for MVP."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Watch a Live Match Timeline (Priority: P1)

A fan opens a match page and sees a live timeline of everything happening in the game — goals,
cards, substitutions, kickoff, half-time, and full-time — without refreshing the page. Events
appear within seconds of occurring, in chronological order, with the current score always visible.

**Why this priority**: This is the core learning objective and product value. If SSE works for
one match timeline, the project succeeds as both a demo and a teaching tool.

**Independent Test**: Open a simulated match, trigger or wait for events, and verify the timeline
updates in real time with correct event types, timestamps, and score. Delivers a working
end-to-end SSE experience.

**Acceptance Scenarios**:

1. **Given** a match is in progress, **When** the user opens the match page, **Then** they see
   the current score, match status (e.g., first half), and all events that have occurred so far.
2. **Given** the user is viewing a live match, **When** a new event occurs (e.g., a goal),
   **Then** the event appears on the timeline within 3 seconds without a page refresh.
3. **Given** the user is viewing a live match, **When** multiple events occur in quick succession,
   **Then** all events appear in correct chronological order with no duplicates or gaps.

---

### User Story 2 - Browse Available Matches (Priority: P2)

A fan lands on the home page and sees a list of World Cup matches grouped by status (live,
upcoming, finished). They can pick any match to open its live timeline or view the final result.

**Why this priority**: Users need a way to discover and navigate to matches. This story is
independent of SSE — it uses standard REST — but is required for a usable app beyond a single
hard-coded match URL.

**Independent Test**: Load the home page, verify match cards show teams, status, and score (if
applicable), and clicking a match navigates to the correct match page.

**Acceptance Scenarios**:

1. **Given** seeded match data exists, **When** the user opens the home page, **Then** they see
   at least one live, one upcoming, and one finished match with team names and status.
2. **Given** the user is on the home page, **When** they click a live match, **Then** they are
   taken to that match's timeline page which begins streaming events.

---

### User Story 3 - Reconnect After Connection Loss (Priority: P3)

A fan's network drops briefly while watching a live match. When connectivity returns, the timeline
catches up automatically — they see any events they missed and the stream resumes without
manual refresh.

**Why this priority**: Reconnection is a core SSE teaching concept and a real-world requirement
for live sports. It builds on P1 but can ship as a follow-up enhancement to the basic stream.

**Independent Test**: Disconnect network mid-match, reconnect, and verify missed events appear
and the live stream resumes.

**Acceptance Scenarios**:

1. **Given** the user is watching a live match with an active stream, **When** the connection
   drops and is restored within 60 seconds, **Then** the timeline shows all events that occurred
   during the outage and continues receiving new events.
2. **Given** the connection was lost, **When** the client reconnects, **Then** the user sees a
   brief reconnecting indicator rather than a broken or frozen timeline.

---

### User Story 4 - Learn How SSE Works (Priority: P4)

A developer visiting the project can read a short explanation of Server-Sent Events, see how
this app uses them, and compare SSE to polling and WebSockets in the context of live sports
data.

**Why this priority**: The project is educational. Documentation makes the code approachable
for learners but is not required for the live feed to function.

**Independent Test**: Navigate to the learn page and verify it explains SSE concepts with
references to what the app demonstrates.

**Acceptance Scenarios**:

1. **Given** the user navigates to the learn section, **When** they read the content, **Then**
   they find explanations of SSE connection lifecycle, named events, and reconnection.
2. **Given** the user reads the comparison section, **When** they review SSE vs polling vs
   WebSockets, **Then** they understand why SSE was chosen for one-way match updates.

---

### Edge Cases

- What happens when a user opens a match that has already finished? They see the full event
  timeline and final score; no live stream is needed (or stream sends a terminal event).
- What happens when a user opens a match that hasn't started? They see scheduled kickoff time
  and teams; the stream connects but no events arrive until kickoff.
- What happens when the event stream endpoint is unavailable? The UI shows a clear error state
  with a retry option rather than silently failing.
- What happens when two browser tabs watch the same match? Each tab receives its own independent
  stream without interfering with the other.
- What happens when simulated events are triggered faster than the UI can render? Events queue
  and display in order without loss.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: System MUST display a chronological timeline of match events for a selected match.
- **FR-002**: System MUST push new match events to connected clients in real time without requiring
  the client to poll.
- **FR-003**: System MUST support the following event types: kickoff, goal, yellow card, red card,
  substitution, half-time, full-time, and match end.
- **FR-004**: System MUST show the current score and match status (scheduled, live, half-time,
  finished) on the match page.
- **FR-005**: System MUST provide a list of matches with team names, status, and score (when
  applicable).
- **FR-006**: System MUST generate match events via simulation for development and demonstration
  (no external sports API required in v1).
- **FR-007**: System MUST allow developers to trigger or start a match simulation for testing.
- **FR-008**: System MUST deliver each event with a timestamp (match minute) and descriptive
  payload sufficient to render the timeline (team, player name where applicable, event type).
- **FR-009**: System MUST handle stream disconnection gracefully and attempt reconnection with
  user-visible status feedback.
- **FR-010**: System MUST serve historical events to a client connecting mid-match so the timeline
  is complete before live events resume.
- **FR-011**: System MUST provide educational content explaining SSE and why it fits live match
  updates.

### Key Entities

- **Match**: A World Cup fixture between two teams. Attributes: home team, away team, scheduled
  start time, current status (scheduled / live / half-time / finished), current score, tournament
  stage (group, knockout, etc.).
- **Match Event**: A discrete occurrence during a match. Attributes: event type, match minute,
  team involved, player name (optional), description text, sequence order. Belongs to one Match.
- **Team**: A national team. Attributes: name, country code, flag identifier.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Users see new match events on the timeline within 3 seconds of the event being
  generated, without refreshing the page.
- **SC-002**: Users can open any seeded match and see a complete, accurate timeline for finished
  matches on first load.
- **SC-003**: After a connection interruption of up to 60 seconds, users see all missed events
  upon reconnection with no manual refresh required.
- **SC-004**: A developer unfamiliar with SSE can read the learn content and explain how this
  app's live feed differs from polling, in under 10 minutes.
- **SC-005**: The home page loads and displays all seeded matches in under 2 seconds on a
  standard broadband connection.

## Assumptions

- Target users are developers learning SSE and soccer fans who want a demo live score experience.
- No user authentication is required for v1; all matches and streams are publicly accessible.
- Match data is simulated/seeded; real 2026 World Cup API integration is deferred to a future phase.
- A small set of seeded matches (3–5) is sufficient for MVP demonstration.
- Mobile-responsive layout is desirable but desktop-first is acceptable for v1.
- English-only UI and content for v1.
