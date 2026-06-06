# Chapter 2: The Rails API — Models, Events, and REST

Chapter 1 showed the bird's-eye flow. This chapter stays on the Rails side: how match data is stored, how an event row triggers score changes, and how JSON endpoints hydrate the Next.js page *before* SSE connects.

The production REST path lives under `api/app/controllers/api/v1/` with views in `api/app/views/api/v1/`. Business logic is deliberately pushed into `app/services/` so controllers stay thin.

## Data model

Three tables, three models. Relationships are conventional Rails:

```mermaid
erDiagram
  teams ||--o{ matches : home_team
  teams ||--o{ matches : away_team
  matches ||--o{ match_events : has
  teams ||--o{ match_events : optional

  teams {
    bigint id PK
    string name
    string country_code UK
    string flag_emoji
  }
  matches {
    bigint id PK
    bigint home_team_id FK
    bigint away_team_id FK
    integer status
    integer home_score
    integer away_score
    boolean demo
  }
  match_events {
    bigint id PK
    bigint match_id FK
    integer event_type
    integer minute
    integer sequence
  }
```

*Diagram note:* `sequence` is unique per match (DB index on `[match_id, sequence]`). Mermaid only supports `PK`, `FK`, and `UK` as single-word keys — not composite constraints like `UK_per_match`.

**`Match#status`** is an enum in [`api/app/models/match.rb`](../api/app/models/match.rb):

```ruby
enum :status, { scheduled: 0, live: 1, half_time: 2, finished: 3 }
```

Status changes are not free-form updates. `transition_to!` enforces a state machine:

```text
scheduled ──► live ──► half_time ──► live ──► finished
                  └──────────────────────► finished
```

If you call `transition_to!(:live)` from `scheduled`, it works. From `finished`, it raises — which protects the timeline from impossible states.

**`MatchEvent`** rows are ordered by `sequence` (unique per match). The SSE `id:` field uses the database primary key (`match_events.id`), which is what the browser sends back as `Last-Event-ID` on reconnect.

## MatchEventCreator — the only front door for new events

Every goal, card, and kickoff flows through [`MatchEventCreator.call`](../api/app/services/match_event_creator.rb). Controllers and the simulator never insert `MatchEvent` directly.

Inside a transaction it:

1. Computes the next `sequence` number
2. Creates the row
3. Applies **side effects** on the parent match
4. After commit, calls `MatchEventBroadcaster.broadcast`

Side effects are the load-bearing design choice:

| `event_type` | Side effect on `Match` |
|--------------|------------------------|
| `kickoff` | `scheduled` → `live`, or `half_time` → `live` (second half) |
| `goal` | Increments `home_score` or `away_score` |
| `half_time` | `live` → `half_time` |
| `match_end` | → `finished` |

```ruby
when "goal"
  increment_score!(event.team)
```

Broadcasting happens **outside** the transaction (after `create!` commits). If broadcast failed, you'd still have consistent DB state — a reasonable trade-off for a teaching app. A production system might outbox the event instead.

## REST controllers

**Index** — [`MatchesController#index`](../api/app/controllers/api/v1/matches_controller.rb) returns four buckets: `demo`, `live`, `scheduled`, `finished`. Demo matches are peeled out so the home page can highlight the SSE teaching match without mixing it into "Upcoming."

**Show / Events** — `show` and `MatchEventsController#index` power the match page SSR in [`web/app/matches/[id]/page.tsx`](../web/app/matches/[id]/page.tsx):

```typescript
const [match, { events }] = await Promise.all([
  getMatch(matchId),
  getMatchEvents(matchId),
]);
```

**Simulate** — [`SimulationsController#create`](../api/app/controllers/api/v1/simulations_controller.rb) is dev/demo only. For `demo: true` matches it always resets first:

```ruby
if reset
  MatchSimulationReset.call(match)
  match.reload
end
SimulateMatchJob.perform_later(match.id)
```

`MatchSimulationReset` deletes all events and zeroes the score — required for "Rerun simulation" to be idempotent.

## JSON shape (jbuilder)

Responses are built with jbuilder partials, e.g. [`_match.json.jbuilder`](../api/app/views/api/v1/matches/_match.json.jbuilder):

```ruby
json.extract! match, :id, :status, :home_score, :away_score, :stage, :demo
json.home_team match.home_team, partial: "api/v1/teams/team", as: :team
```

REST uses `event_type`. SSE payloads use `type` *and* `event_type` (see Chapter 3) — the frontend normalizes this in `appendEvent`.

## CORS — why the browser can call port 3001

[`api/config/initializers/cors.rb`](../api/config/initializers/cors.rb) allows `http://localhost:3000` with all standard methods. Without it, `EventSource` from the Next.js origin would fail silently in the browser console. SSE responses also need `Access-Control-Allow-Origin` on the stream endpoint — `rack-cors` handles this for the whole API.

## Active Job in development

[`api/config/environments/development.rb`](../api/config/environments/development.rb) sets:

```ruby
config.active_job.queue_adapter = :async
```

`SimulateMatchJob` runs on a **background thread** in the same Puma process. That matters for Chapter 3: the SSE controller thread and the job thread are different, which is why `MatchStreamRegistry` exists.

## Seeds — your playground data

[`api/db/seeds.rb`](../api/db/seeds.rb) creates the demo match (Japan vs South Korea, `demo: true`), a few live/finished fixtures, and sample events. Re-run anytime:

```bash
cd api && bin/rails db:seed
```

Chapter 3 covers what happens after `SimulateMatchJob` starts emitting events into the open SSE connection.

## Try it out

Try each step yourself first — expand the solution only when stuck.

1. In `rails console`, create a goal event for the demo match and observe the score change.

   <details>
   <summary><b>Solution</b></summary>

   ```bash
   cd api && bin/rails console
   ```

   ```ruby
   match = Match.demo_match
   home = match.home_team
   MatchEventCreator.call(
     match: match,
     event_type: :goal,
     minute: 99,
     team: home,
     player_name: "Console Striker"
   )
   match.reload.home_score
   ```

   Expected: score incremented by 1. If the match was `scheduled`, status is now `live` from the kickoff side effect chain — you may need a kickoff first, or start from a live demo after simulation.

   This shows that all domain side effects live in `MatchEventCreator`, not in controllers.

   </details>

2. Call `GET /api/v1/matches/:id/events?since_id=N` and explain when the frontend uses this parameter.

   <details>
   <summary><b>Solution</b></summary>

   ```bash
   curl -s "http://localhost:3001/api/v1/matches/6/events?since_id=0" -H "Accept: application/json" | head -c 400
   ```

   [`MatchEventsController#index`](../api/app/controllers/api/v1/match_events_controller.rb) filters with `after_id(params[:since_id])`. [`useMatchStream`](../web/hooks/useMatchStream.ts) calls this on stream `error` when `EventSource` closes, to catch up on missed events — a REST fallback layered under SSE.

   </details>

3. Attempt an invalid status transition in console and read the error.

   <details>
   <summary><b>Solution</b></summary>

   ```ruby
   match = Match.demo_match
   match.update!(status: :finished)
   match.transition_to!(:live)
   ```

   Expected: `ArgumentError: Cannot transition from finished to live`. The state machine in [`Match#transition_to!`](../api/app/models/match.rb) prevents rewinding a finished match without a reset.

   </details>

4. Add a `venue` field to the JSON output (it already exists on the model) by editing the jbuilder partial — confirm it appears in `curl`.

   <details>
   <summary><b>Solution</b></summary>

   In [`api/app/views/api/v1/matches/_match.json.jbuilder`](../api/app/views/api/v1/matches/_match.json.jbuilder), ensure:

   ```ruby
   json.extract! match, :id, :status, :scheduled_at, :home_score, :away_score,
                 :stage, :venue, :current_minute, :demo
   ```

   (`venue` may already be present — if so, verify with:)

   ```bash
   curl -s http://localhost:3001/api/v1/matches/6 -H "Accept: application/json" | ruby -rjson -e 'p JSON.parse(STDIN.read)["venue"]'
   ```

   Expected: `"Demo Stadium"` for the seeded demo match.

   </details>
