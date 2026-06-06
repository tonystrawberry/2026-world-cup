# Quickstart: World Cup Live Feed

**Branch**: `001-world-cup-live-feed`

## Prerequisites

- Ruby 3.3+ and Bundler
- Node.js 20+ and npm
- Git

## Project Layout

```text
2026-world-cup/
├── api/          # Rails 8 API-only (port 3001)
├── web/          # Next.js 15 App Router (port 3000)
└── specs/        # Spec Kit artifacts
```

## Initial Setup (after implementation)

```bash
# Clone and branch (already on 001-world-cup-live-feed)
cd 2026-world-cup

# API
cd api
bundle install
bin/rails db:setup          # create, migrate, seed
bin/rails server -p 3001

# Web (new terminal)
cd web
npm install
echo "NEXT_PUBLIC_API_URL=http://localhost:3001" > .env.local
npm run dev                  # http://localhost:3000
```

## Try the Live Feed

1. Open **http://localhost:3000** — see match list (live, upcoming, finished)
2. Click **Brazil vs France** (live match)
3. Timeline shows seeded events; score displayed at top
4. Trigger simulation:
   ```bash
   curl -X POST http://localhost:3001/api/v1/matches/1/simulate
   ```
5. Watch new events appear on the timeline within ~3 seconds (no refresh)

## Verify SSE Directly

```bash
curl -N -H "Accept: text/event-stream" \
  http://localhost:3001/api/v1/matches/1/stream
```

Expected output:

```text
retry: 3000

event: kickoff
id: 1
data: {"type":"kickoff",...}
```

Press Ctrl+C to stop.

## Test Reconnection

1. Open match page in browser
2. Stop Rails server (`Ctrl+C`)
3. Observe "Reconnecting…" indicator
4. Restart Rails server
5. Timeline catches up with missed events automatically

## Run Tests

```bash
# API
cd api && bundle exec rspec

# Frontend
cd web && npm test
```

## Key URLs

| URL | Purpose |
|-----|---------|
| http://localhost:3000 | Match list (Next.js) |
| http://localhost:3000/matches/1 | Live timeline |
| http://localhost:3000/learn | SSE educational content |
| http://localhost:3001/api/v1/matches | REST API |
| http://localhost:3001/api/v1/matches/1/stream | SSE stream |

## Troubleshooting

| Problem | Fix |
|---------|-----|
| SSE events not appearing in browser | Confirm `NEXT_PUBLIC_API_URL` points to port 3001; check CORS |
| Stream stalls | Heartbeat every 15s should prevent idle timeout; check proxy buffering |
| Empty timeline on finished match | REST `GET /matches/:id/events` should return full history |
| Simulation not running | Check Active Job adapter; run `bin/rails solid_queue:start` if using Solid Queue |
