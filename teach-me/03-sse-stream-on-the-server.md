# Chapter 3: Server-Sent Events on the Rails Side

Chapter 2 ended with `MatchEventBroadcaster.broadcast` firing after each new row. This chapter follows that payload into [`StreamsController#show`](../api/app/controllers/api/v1/streams_controller.rb) — the heart of the repo — and explains the wire format, replay semantics, and the thread-safe registry that connects background jobs to open HTTP connections.

## What SSE looks like on the wire

SSE is not JSON over HTTP. It is **text** with a line-based framing defined in the HTML spec. [`Sse::Formatter`](../api/app/services/sse/formatter.rb) builds each message:

```ruby
def self.event(event_name, id, data)
  payload = data.is_a?(String) ? data : data.to_json
  <<~SSE
    event: #{event_name}
    id: #{id}
    data: #{payload}

  SSE
end
```

A goal might appear as:

```text
event: goal
id: 63
data: {"type":"goal","id":63,"minute":12,"sequence":2,...}

```

Note the blank line — it terminates the message. Comments (`: keepalive`) and `retry: 3000` are also valid SSE lines; this repo uses both.

| Line | Purpose in this repo |
|------|----------------------|
| `retry: 3000` | Sent once at stream start — browser waits 3s before reconnect |
| `event: goal` | Named event — client listens with `addEventListener("goal", ...)` |
| `id: 63` | Becomes `Last-Event-ID` on reconnect |
| `data: {...}` | JSON payload from `MatchEventBroadcaster.build_payload` |
| `: keepalive` | Heartbeat every 15s so proxies don't idle-timeout the connection |

Full contract: [`specs/001-world-cup-live-feed/contracts/sse-events.md`](../specs/001-world-cup-live-feed/contracts/sse-events.md).

## StreamsController lifecycle

[`StreamsController`](../api/app/controllers/api/v1/streams_controller.rb) includes `ActionController::Live` — Rails' way to hold a response open and write chunks over time.

```mermaid
stateDiagram-v2
  [*] --> OpenStream: GET /stream
  OpenStream --> ReplayHistory: write retry + replay_events
  ReplayHistory --> SubscribeRegistry: match not finished
  ReplayHistory --> TerminalClose: match finished
  SubscribeRegistry --> WaitLoop: poll MatchStreamRegistry queue
  WaitLoop --> WriteEvent: payload received
  WriteEvent --> WaitLoop: not match_end
  WriteEvent --> TerminalClose: match_end
  TerminalClose --> [*]: stream.close
```

**Replay first.** On connect, the controller reads `Last-Event-ID` from the request header and replays rows with `id > last_event_id`:

```ruby
events = match.match_events.after_id(last_event_id).ordered
events.each do |event|
  stream.write(Sse::Formatter.event(event.event_type, event.id, payload))
end
```

Concrete example — browser reconnects with `Last-Event-ID: 60`, DB has events 58–62:

| Event id | Replayed? |
|----------|-----------|
| 58 | No |
| 59 | No |
| 60 | No (equal to header) |
| 61 | Yes |
| 62 | Yes |

**Then live loop.** After replay, the controller subscribes to [`MatchStreamRegistry`](../api/app/services/match_stream_registry.rb) and polls a `Queue` every 200ms (`POLL_INTERVAL`), sending heartbeats when idle for 15s.

Why not block forever on `queue.pop`? An earlier version slept 15 seconds on empty queue and delayed events. The poll loop trades a little CPU for responsive delivery.

## MatchStreamRegistry — bridging threads

`SimulateMatchJob` runs on Active Job's `:async` thread pool. The SSE request runs on a Puma thread. They must communicate in-process:

```mermaid
flowchart LR
  Job["SimulateMatchJob\n(api/app/jobs)"]
  Creator["MatchEventCreator"]
  BC["MatchEventBroadcaster"]
  Reg["MatchStreamRegistry\nMutex + Hash"]
  SSE["StreamsController#show\nQueue per subscriber"]

  Job --> Creator --> BC --> Reg
  Reg --> SSE
```

```ruby
def self.publish(match_id, payload)
  targets = mutex.synchronize { subscribers[match_id]&.dup || [] }
  targets.each { |queue| queue << payload }
end
```

Each open stream gets its own `Queue`. Multiple tabs watching the same match each receive a copy — by design.

**Alternative considered:** Redis pub/sub for multi-process deployment. Rejected for v1 — operational cost not justified for a teaching app running single Puma. If you scale to multiple workers, this registry must be replaced or only one worker must handle SSE.

## MatchSimulator — scripted drama

[`MatchSimulator`](../api/app/services/match_simulator.rb) iterates `SIMULATION_STEPS` — kickoff, goals, cards, half-time, match_end — calling `MatchEventCreator` and sleeping 2 seconds between steps (skipped in test):

```ruby
SIMULATION_STEPS.each do |step|
  break if @match.reload.finished?
  MatchEventCreator.call(match: @match, event_type: step[:event_type], ...)
  sleep 2 unless Rails.env.test?
end
```

Each step triggers broadcast → registry → every subscribed SSE queue → browser.

## Headers that matter

```ruby
response.headers["Content-Type"] = "text/event-stream; charset=utf-8"
response.headers["Cache-Control"] = "no-cache, no-transform"
response.headers["X-Accel-Buffering"] = "no"
```

`X-Accel-Buffering: no` tells nginx (if you deploy behind it) not to buffer the response — buffered SSE looks "broken" because events arrive in bursts.

## Debugging without the browser

From [`README.md`](../README.md):

```bash
curl -N -H "Accept: text/event-stream" http://localhost:3001/api/v1/matches/6/stream
```

In another terminal:

```bash
curl -X POST http://localhost:3001/api/v1/matches/6/simulate -H "Accept: application/json"
```

You should see events appear in the first terminal as they are created. If curl works but the browser does not, the bug is client-side (Chapter 4). If curl is silent, debug the registry and job.

Chapter 4 follows the same bytes into `EventSource` and React state.

## Try it out

Try each step yourself first — expand the solution only when stuck.

1. Add a temporary `Rails.logger.info` in `MatchStreamRegistry.publish` and count publishes during one simulation.

   <details>
   <summary><b>Solution</b></summary>

   In [`api/app/services/match_stream_registry.rb`](../api/app/services/match_stream_registry.rb):

   ```ruby
   def self.publish(match_id, payload)
     Rails.logger.info("[SSE publish] match=#{match_id} type=#{payload[:type]}")
     targets = mutex.synchronize { subscribers[match_id]&.dup || [] }
     targets.each { |queue| queue << payload }
   end
   ```

   Restart Rails, open a stream in curl, POST simulate, watch `api/log/development.log`. Expected: one log line per simulated step (~11 lines per full run).

   Remove the log line when done — it is noisy.

   </details>

2. While a stream is open in curl, POST simulate twice without reset on a **non-demo** live match. What breaks and why?

   <details>
   <summary><b>Solution</b></summary>

   Find a live non-demo id from `curl .../matches` → `"live"`. POST simulate twice:

   ```bash
   curl -X POST http://localhost:3001/api/v1/matches/1/simulate -H "Accept: application/json"
   ```

   Second run may hit duplicate `sequence` validation or append duplicate kickoffs — `MatchSimulator` does not reset non-demo matches. Demo matches always reset via `SimulationsController`. This teaches why `demo: true` and `MatchSimulationReset` exist.

   </details>

3. Read [`spec/integration/sse_stream_spec.rb`](../api/spec/integration/sse_stream_spec.rb) and run it.

   <details>
   <summary><b>Solution</b></summary>

   ```bash
   cd api && bundle exec rspec spec/integration/sse_stream_spec.rb
   ```

   Expected: 3 examples, 0 failures. The spec asserts `retry: 3000`, named events, and `Last-Event-ID` replay — the same contract your browser relies on.

   </details>

4. Change `HEARTBEAT_INTERVAL` to `5` in `StreamsController`, reconnect curl, and observe heartbeats during idle.

   <details>
   <summary><b>Solution</b></summary>

   Edit [`api/app/controllers/api/v1/streams_controller.rb`](../api/app/controllers/api/v1/streams_controller.rb), restart server, open stream without simulating:

   ```bash
   curl -N -H "Accept: text/event-stream" http://localhost:3001/api/v1/matches/6/stream
   ```

   Expected: `: keepalive` comments roughly every 5 seconds. Revert to 15 when finished — shorter intervals are noisier in logs.

   </details>
