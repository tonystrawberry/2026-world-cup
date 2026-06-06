# Chapter 6: Running Locally and Taking It Beyond localhost

You now understand the data model, SSE server, client hook, and test contracts. This chapter is about **operations**: starting the stack correctly, the environment variables and ports that must align, what the scaffolded deployment files imply, and the production gotchas this teaching codebase intentionally punts on.

## Local development — the happy path

Everything assumes **two terminals** and **two ports**. From [`README.md`](../README.md) and [`specs/001-world-cup-live-feed/quickstart.md`](../specs/001-world-cup-live-feed/quickstart.md):

**Prerequisites:** Ruby 3.3+ (Dockerfile pins 3.2.2 for production images — use `ruby -v` locally), Bundler, Node.js 20+, npm.

**Terminal 1 — API (port 3001):**

```bash
cd api
bundle install
bin/rails db:setup    # create, migrate, seed demo + fixtures
bin/rails server -p 3001
```

**Terminal 2 — Web (port 3000):**

```bash
cd web
npm install
cp .env.local.example .env.local   # sets NEXT_PUBLIC_API_URL=http://localhost:3001
npm run dev
```

Open **http://localhost:3000**. The seeded **SSE Demo** match (Japan vs South Korea) is the best starting point — look for `demo: true` in the API response. Match ids depend on seed order; discover yours:

```bash
curl -s http://localhost:3001/api/v1/matches -H "Accept: application/json" | ruby -rjson -e 'p JSON.parse(STDIN.read)["demo"]["id"]'
```

Use that id in `/matches/:id`, simulate POSTs, and curl streams. README examples still say `/matches/1` in places — always prefer the demo id or the live Brazil vs France fixture.

```mermaid
flowchart LR
  Browser["Browser :3000"]
  Next["Next.js dev server\nweb/app/matches/[id]/page.tsx"]
  Rails["Rails Puma :3001"]
  Job["SimulateMatchJob\n:async adapter"]
  DB[("SQLite\napi/storage/*.sqlite3")]

  Browser -->|"HTML SSR"| Next
  Next -->|"GET /api/v1/matches/:id"| Rails
  Browser -->|"EventSource /stream"| Rails
  Browser -->|"POST /simulate"| Rails
  Rails --> Job
  Rails --> DB
  Job --> DB
```

## Environment variables that matter

| Variable | Where | Default | Effect if wrong |
|----------|-------|---------|-----------------|
| `NEXT_PUBLIC_API_URL` | `web/.env.local` | `http://localhost:3001` | SSR fetch fails; EventSource points nowhere |
| `CORS_ORIGIN` | Rails env | `http://localhost:3000` | Browser blocks REST and SSE from Next origin |
| `RAILS_ENV` | implicit | `development` | Changes job adapter, logging, caching |

CORS is configured in [`api/config/initializers/cors.rb`](../api/config/initializers/cors.rb):

```ruby
origins ENV.fetch("CORS_ORIGIN", "http://localhost:3000")
```

For a staging deploy where Next.js is at `https://app.example.com`, set `CORS_ORIGIN` on the API container to that origin — not `*`, if you care about cookies later.

Next.js reads `NEXT_PUBLIC_*` at **build time** for client bundles. Changing `.env.local` requires restarting `npm run dev` (and `npm run build` for production web builds).

## Active Job in development vs test

[`config/environments/development.rb`](../api/config/environments/development.rb):

```ruby
config.active_job.queue_adapter = :async
```

Simulations enqueue `SimulateMatchJob`, which runs on a Ruby thread pool **inside the same Puma process**. That is why [`MatchStreamRegistry`](../api/app/services/match_stream_registry.rb) works — job thread and SSE thread share memory.

Test env uses `:test` adapter — specs assert `have_enqueued_job` without executing the simulator.

**Quickstart caveat:** [`quickstart.md`](../specs/001-world-cup-live-feed/quickstart.md) mentions Solid Queue if events stall. This repo uses `:async` in development, not Solid Queue. If simulation never runs, check logs for job errors, not a missing `solid_queue:start`.

## Triggering and debugging the pipeline

**Full UI path:**

1. Open demo match page.
2. Click **Start Demo** / **Rerun Simulation**.
3. `MatchDetail` → `startSimulation(id, { reset: true })` → `POST /api/v1/matches/:id/simulate`.
4. `MatchSimulationReset` clears events (demo only) → `SimulateMatchJob` → `MatchSimulator` steps.
5. Each step → `MatchEventCreator` → `MatchEventBroadcaster` → registry → open SSE connections → `useMatchStream` appends rows.

**Headless path (isolates server from client):**

```bash
# Terminal A
curl -N -H "Accept: text/event-stream" http://localhost:3001/api/v1/matches/6/stream

# Terminal B
curl -X POST http://localhost:3001/api/v1/matches/6/simulate -H "Accept: application/json"
```

If A shows events but the browser does not, debug Chapter 4 (CORS, `NEXT_PUBLIC_API_URL`, `shouldConnect`). If A is silent, debug Chapter 3 (job, registry, match not `finished` before loop).

**Reconnect drill** (from quickstart): stop Rails mid-stream, observe client "Reconnecting…", restart Rails — replay via `Last-Event-ID` should backfill missed events.

## Production scaffolding — what ships but isn't configured

Rails 8 generated deployment artifacts aimed at [Kamal](https://kamal-deploy.org):

| File | Purpose |
|------|---------|
| [`api/Dockerfile`](../api/Dockerfile) | Multi-stage production image, Thruster on port 80 |
| [`api/config/deploy.yml`](../api/config/deploy.yml) | Kamal service definition (placeholder IP/registry) |
| [`api/.github/workflows/ci.yml`](../api/.github/workflows/ci.yml) | Brakeman + bundler-audit + RuboCop — **no RSpec, no deploy** |

The Dockerfile runs:

```dockerfile
CMD ["./bin/thrust", "./bin/rails", "server"]
```

Thruster adds compression and X-Sendfile in front of Puma — fine for JSON; for SSE you still need `X-Accel-Buffering: no` (already set in `StreamsController`) and a reverse proxy that does not buffer `text/event-stream`.

**Web deployment** is standard Next.js: `npm run build && npm run start`, with `NEXT_PUBLIC_API_URL` pointing at the public API host. The browser calls the API directly — Next.js does not proxy SSE in this architecture (Chapter 1).

## Production gotchas this repo accepts

**In-process pub/sub does not survive multiple Puma workers or hosts.** `MatchStreamRegistry` is a class-variable `Hash` in one Ruby process. Kamal's default can run multiple containers — a job in container A would not reach SSE subscribers on container B.

| Scale step | Registry approach |
|------------|-------------------|
| Single Puma, 1 worker (dev) | Current `MatchStreamRegistry` — works |
| Multiple workers, one host | Broken unless SSE sticky to one worker |
| Multiple hosts / containers | Need Redis pub/sub, Postgres LISTEN/NOTIFY, or dedicated SSE service |

**SQLite + Docker volume.** [`deploy.yml`](../api/config/deploy.yml) mounts `api_storage:/rails/storage` for the DB file — adequate for a demo, not for high write concurrency.

**No auth.** Stream and simulate endpoints are open. Fine for teaching; add tokens before exposing publicly.

**Long-lived connections and timeouts.** Load balancers often default to 60s idle timeout. Heartbeats every 15s in `StreamsController` exist partly to keep connections alive through proxies.

| Deployment choice | This repo | When you'd pick differently |
|-------------------|-----------|----------------------------|
| SSE transport | Native HTTP + ActionController::Live | WebSocket if you need client→server on same socket |
| Job backend | `:async` in dev | Solid Queue / Sidekiq in production |
| DB | SQLite | Postgres when multiple writers or replicas |
| Frontend tests | `npm run build` only | Vitest + MSW for hook regression |

## Educational pages in the running app

Beyond `teach-me/`, the app ships [`web/app/learn/page.tsx`](../web/app/learn/page.tsx) at **http://localhost:3000/learn** — in-app SSE explanation with Tailwind styling (no typography plugin). Use it as a quick reference while reading these chapters.

Design contracts remain the source of truth for wire formats: [`specs/001-world-cup-live-feed/contracts/sse-events.md`](../specs/001-world-cup-live-feed/contracts/sse-events.md) and [`contracts/openapi.yaml`](../specs/001-world-cup-live-feed/contracts/openapi.yaml).

You now have the full path: architecture → Rails domain → SSE server → React client → tests → operations. The best next step is to break something on purpose — drop `retry:`, rename an SSE event type, or deploy behind nginx without buffering disabled — and trace the failure through the chapter that owns that layer.

## Try it out

Try each step yourself first — expand the solution only when stuck.

1. Run the reconnect drill: stream with curl, kill Rails mid-simulation, restart, reconnect with `Last-Event-ID`.

   <details>
   <summary><b>Solution</b></summary>

   Terminal A:

   ```bash
   curl -N -H "Accept: text/event-stream" http://localhost:3001/api/v1/matches/6/stream
   ```

   Terminal B: POST simulate. After a few events appear, Ctrl+C Rails in terminal 1. Note curl exits.

   Restart Rails. Find the last event id from the partial output (e.g. `id: 45`). Reconnect:

   ```bash
   curl -N -H "Accept: text/event-stream" -H "Last-Event-ID: 45" \
     http://localhost:3001/api/v1/matches/6/stream
   ```

   Expected: only events with id > 45 replay, then live events if the match is still running. Demonstrates the same header the browser sends automatically.

   </details>

2. Point `CORS_ORIGIN` at the wrong origin and observe the browser error.

   <details>
   <summary><b>Solution</b></summary>

   Start Rails with:

   ```bash
   cd api && CORS_ORIGIN=http://localhost:9999 bin/rails server -p 3001
   ```

   Reload the match page at `:3000`. Open DevTools → Network. EventSource and fetches fail with CORS errors. Restore default (omit env var or set `http://localhost:3000`).

   </details>

3. Build the API Docker image locally and run it (requires `config/master.key`).

   <details>
   <summary><b>Solution</b></summary>

   ```bash
   cd api
   docker build -t world-cup-api .
   docker run --rm -p 3001:80 -e RAILS_MASTER_KEY="$(cat config/master.key)" world-cup-api
   ```

   In another terminal:

   ```bash
   curl -s http://localhost:3001/api/v1/matches -H "Accept: application/json"
   ```

   Expected: JSON response (empty or seeded depending on entrypoint migrations). Web app still needs `NEXT_PUBLIC_API_URL=http://localhost:3001`. Note: fresh container may need `db:prepare` via entrypoint — check [`bin/docker-entrypoint`](../api/bin/docker-entrypoint).

   </details>

4. Verify the frontend build passes and list what it does *not* test.

   <details>
   <summary><b>Solution</b></summary>

   ```bash
   cd web && npm run build
   ```

   Expected: successful Next.js production build. This compiles TypeScript and validates App Router pages — it does **not** run `useMatchStream` against a live server. Compare with `bundle exec rspec` on the API side (Chapter 5).

   </details>

5. Read [`api/config/deploy.yml`](../api/config/deploy.yml) and list three values you would change before a real deploy.

   <details>
   <summary><b>Solution</b></summary>

   At minimum:

   1. `servers.web` — replace `192.168.0.1` with your host(s).
   2. `registry.server` — use ghcr.io or Docker Hub, not `localhost:5555`.
   3. `env.clear` — add `CORS_ORIGIN=https://your-nextjs-domain.com`.

   Optionally enable `proxy.ssl` and uncomment job hosts if moving off `:async` to a dedicated job container. Each change maps to a production gotcha discussed above — especially CORS and multi-container SSE.

   </details>
