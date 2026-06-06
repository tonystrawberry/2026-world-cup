# Chapter 5: Testing — What the Suite Protects (and What It Skips)

Chapters 2–4 walked the production path from `MatchEventCreator` through SSE to `EventSource`. This chapter reads [`api/spec/`](../api/spec/) — the only automated test suite in the repo — and explains what behaviours the maintainers treat as load-bearing, which design choices make those tests possible, and what is deliberately left to manual verification.

## How to run the suite

From the repo root, use the documented form from [`README.md`](../README.md):

```bash
cd api && bundle exec rspec
```

Prerequisites (first time only):

```bash
cd api && bundle install && bin/rails db:test:prepare
```

The web app has **no unit tests** — only `npm run build` as a compile check. If frontend behaviour regresses, you notice it in the browser or during build, not in CI.

Current count: **12 examples, 0 failures, 3 pending** (empty model spec stubs).

## Test layout

```text
api/spec/
├── rails_helper.rb              # transactional fixtures, json_headers helper
├── integration/
│   └── sse_stream_spec.rb       # SSE wire contract — highest value
├── requests/api/v1/
│   ├── matches_spec.rb          # REST show + events + since_id
│   ├── matches_index_spec.rb    # grouped list + demo slot
│   └── simulations_spec.rb      # demo reset + job enqueue
├── services/
│   └── match_stream_registry_spec.rb
└── models/
    ├── match_spec.rb            # PENDING — empty stub
    ├── match_event_spec.rb      # PENDING
    └── team_spec.rb             # PENDING
```

```mermaid
flowchart TB
  subgraph load_bearing ["Load-bearing specs"]
    SSE["sse_stream_spec.rb\nwire format + replay"]
    REST["matches_spec.rb\nREST JSON shape"]
    SIM["simulations_spec.rb\ndemo reset contract"]
    REG["match_stream_registry_spec.rb\npub/sub unit"]
  end

  subgraph skipped ["Not tested automatically"]
    LIVE["Live job → SSE end-to-end\n(thread timing)"]
    WEB["useMatchStream.ts\n(no Jest/Vitest)"]
    MODEL["Match#transition_to!\n(model spec pending)"]
  end
```

## The SSE contract test — why it exists

[`spec/integration/sse_stream_spec.rb`](../api/spec/integration/sse_stream_spec.rb) is the spec that would catch the most user-visible regressions. It treats the stream response as **plain text**, not JSON:

```ruby
get "/api/v1/matches/#{match.id}/stream", headers: stream_headers

expect(response.headers["Content-Type"]).to include("text/event-stream")
expect(response.body).to include("retry: 3000")
expect(response.body).to include("event: kickoff")
expect(response.body).to match(/data: \{.*"type":"kickoff"/)
```

This directly encodes [`specs/001-world-cup-live-feed/contracts/sse-events.md`](../specs/001-world-cup-live-feed/contracts/sse-events.md). If someone changes `Sse::Formatter` or drops the `retry:` line, this spec fails before the browser does.

### Last-Event-ID replay — stepped walkthrough

The second example proves reconnect semantics from Chapter 3:

| DB rows | id | event_type |
|---------|-----|------------|
| 1 | kickoff | kickoff |
| 2 | goal | goal |
| 3 | match_end | match_end |

Request: `Last-Event-ID: 1` (kickoff's id).

| Check | Expected |
|-------|----------|
| Body contains kickoff id line | **No** — id ≤ header is skipped |
| Body contains `event: goal` | **Yes** |
| Body contains goal id | **Yes** |

The client in Chapter 4 relies on this exact behaviour when the browser reconnects after a network blip.

**Why not test the live loop?** A request spec that blocks on `queue.pop` while a job publishes would be flaky across CI runners and timing. Instead, the registry is tested in isolation and the formatter/replay path is tested synchronously.

## Request specs — REST as the stable interface

[`matches_spec.rb`](../api/spec/requests/api/v1/matches_spec.rb) locks the JSON the Next.js server component reads on first paint:

```ruby
get "/api/v1/matches/#{match.id}/events", headers: json_headers, params: { since_id: first_id }
events = response.parsed_body["events"]
expect(events.length).to eq(1)
expect(events.first["event_type"]).to eq("goal")
```

Note the field name: **`event_type`**, not `type`. That asymmetry with SSE payloads is why [`useMatchStream`](../web/hooks/useMatchStream.ts) normalizes both — a regression here would only show up in SSR or after reconnect, not in a quick curl of the stream.

[`matches_index_spec.rb`](../api/spec/requests/api/v1/matches_index_spec.rb) asserts the grouped list shape including the `demo` key — the home page's highlighted rerun card depends on it.

## Simulation spec — demo reset without running the job

[`simulations_spec.rb`](../api/spec/requests/api/v1/simulations_spec.rb) uses Active Job's test adapter (configured in [`config/environments/test.rb`](../api/config/environments/test.rb)):

```ruby
expect {
  post "/api/v1/matches/#{demo_match.id}/simulate", headers: json_headers
}.to have_enqueued_job(SimulateMatchJob).with(demo_match.id)

demo_match.reload
expect(demo_match.match_events.count).to eq(0)
```

It verifies **reset side effects** and **job enqueue**, not the full 20-second simulation. Running `MatchSimulator` in CI would slow every build and still not prove SSE delivery — that's the split between unit/request tests and manual demo testing.

| Test strategy | Chosen | Rejected |
|---------------|--------|----------|
| SSE wire format | Sync request spec on finished match | Capybara + headless browser |
| Simulation | Assert enqueue + DB reset | Sleep through full SIMULATION_STEPS |
| Registry | Direct unit spec on Queue | Thread-stress integration test |
| Frontend hook | None | Would need jsdom + mock EventSource |

## MatchStreamRegistry — the smallest useful unit test

[`match_stream_registry_spec.rb`](../api/spec/services/match_stream_registry_spec.rb) is 20 lines and documents the pub/sub contract from Chapter 3:

```ruby
queue = described_class.subscribe(42)
described_class.publish(42, { type: "goal", id: 1 })
expect(queue.pop(true)).to eq({ type: "goal", id: 1 })
```

If `publish` stopped copying the subscriber list under the mutex, or `unsubscribe` leaked queues, this fails immediately — without spinning up Puma or ActionController::Live.

## What makes testing easy here

**Service objects with single entry points.** `MatchEventCreator.call` and `MatchEventBroadcaster.build_payload` are callable from specs without HTTP. The SSE spec reuses `build_payload` indirectly via `replay_events`.

**Finished matches short-circuit the live loop.** `StreamsController#show` replays history and closes when `match.finished?` — so the integration spec never enters the infinite poll loop. Clever test design exploiting production branching.

**Transactional fixtures.** [`rails_helper.rb`](../api/spec/rails_helper.rb) sets `use_transactional_fixtures = true` — each example rolls back DB changes.

## What makes testing hard (and what's missing)

**ActionController::Live + threads.** The path from `SimulateMatchJob` → registry → open SSE connection crosses threads. No spec currently opens a stream *while* a job runs.

**Model validations and state machine.** [`match_spec.rb`](../api/spec/models/match_spec.rb) is still `pending`. `transition_to!` invalid transitions (Chapter 2 exercise) are untested.

**Frontend.** No Vitest/Jest. `useMatchStream` reconnect logic, `shouldConnect`, and `match_end` close behaviour are verified by hand.

**CI does not run RSpec.** [`api/.github/workflows/ci.yml`](../api/.github/workflows/ci.yml) runs Brakeman, bundler-audit, and RuboCop only — not `bundle exec rspec`. Tests pass locally but won't block a PR on GitHub until someone adds a test job.

Chapter 6 covers how this code runs in development and what changes when you leave localhost.

## Try it out

Try each step yourself first — expand the solution only when stuck.

1. Run only the SSE integration file and read the failure if you break `retry: 3000`.

   <details>
   <summary><b>Solution</b></summary>

   ```bash
   cd api && bundle exec rspec spec/integration/sse_stream_spec.rb
   ```

   Temporarily comment out `stream.write(Sse::Formatter.retry_ms)` in [`StreamsController#show`](../api/app/controllers/api/v1/streams_controller.rb). Re-run — first example fails on `expect(response.body).to include("retry: 3000")`. Restore the line.

   This ties the spec directly to the browser's reconnect interval from Chapter 3.

   </details>

2. Implement one real model example for `Match#transition_to!` rejecting illegal transitions.

   <details>
   <summary><b>Solution</b></summary>

   Replace the pending block in [`api/spec/models/match_spec.rb`](../api/spec/models/match_spec.rb):

   ```ruby
   require "rails_helper"

   RSpec.describe Match, type: :model do
     let!(:home) { Team.create!(name: "A", country_code: "AAA", flag_emoji: "A") }
     let!(:away) { Team.create!(name: "B", country_code: "BBB", flag_emoji: "B") }

     it "rejects transition from finished to live" do
       match = Match.create!(
         home_team: home, away_team: away,
         scheduled_at: Time.current, status: :finished,
         stage: "Test", home_score: 1, away_score: 0
       )

       expect { match.transition_to!(:live) }.to raise_error(ArgumentError, /Cannot transition/)
     end
   end
   ```

   ```bash
   cd api && bundle exec rspec spec/models/match_spec.rb
   ```

   Expected: 1 example, 0 failures. Pending count drops by one.

   </details>

3. Add an assertion to `simulations_spec.rb` that non-demo matches do **not** reset events (expect 422 or unchanged count — check actual controller behaviour first).

   <details>
   <summary><b>Solution</b></summary>

   Read [`SimulationsController`](../api/app/controllers/api/v1/simulations_controller.rb) — non-demo live matches enqueue the job without reset. Add to [`simulations_spec.rb`](../api/spec/requests/api/v1/simulations_spec.rb):

   ```ruby
   let!(:live_match) do
     Match.create!(
       home_team: home, away_team: away,
       scheduled_at: Time.current, status: :live,
       stage: "Group A", demo: false
     )
   end

   it "does not reset a non-demo match" do
     live_match.match_events.create!(event_type: :kickoff, minute: 0, sequence: 1, description: "K")
     post "/api/v1/matches/#{live_match.id}/simulate", headers: json_headers
     expect(live_match.reload.match_events.count).to eq(1)
   end
   ```

   Run `bundle exec rspec spec/requests/api/v1/simulations_spec.rb`. Documents the demo-only reset rule from Chapter 2.

   </details>

4. Add a CI step that runs RSpec — or run the full suite locally and note what would fail in CI today.

   <details>
   <summary><b>Solution</b></summary>

   Local:

   ```bash
   cd api && bundle exec rspec
   ```

   To add CI, append to [`api/.github/workflows/ci.yml`](../api/.github/workflows/ci.yml) a `test` job with `ruby/setup-ruby`, `bin/rails db:test:prepare`, and `bundle exec rspec`. Today, merging broken specs would not fail GitHub Actions — only local discipline catches it.

   </details>
