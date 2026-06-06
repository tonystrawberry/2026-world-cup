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

Open **http://localhost:3000** for the match list, or **http://localhost:3000/matches/1** for a live timeline.

Trigger a simulation:

```bash
curl -X POST http://localhost:3001/api/v1/matches/1/simulate
```

Debug SSE directly:

```bash
curl -N -H "Accept: text/event-stream" http://localhost:3001/api/v1/matches/1/stream
```

## Stack

| Layer | Tech |
|-------|------|
| API | Rails 8 API-only, ActionController::Live, SQLite |
| Web | Next.js 16, React, TypeScript, Tailwind CSS |
| Real-time | Server-Sent Events (native `EventSource`) |

## Docs

- [Quickstart](specs/001-world-cup-live-feed/quickstart.md)
- [SSE contract](specs/001-world-cup-live-feed/contracts/sse-events.md)
- [Learn SSE in the app](http://localhost:3000/learn)

## Tests

```bash
cd api && bundle exec rspec
cd web && npm run build
```
