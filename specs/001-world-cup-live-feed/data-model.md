# Data Model: World Cup Live Match Feed

**Phase 1 output** | **Date**: 2026-06-06

## Entity Relationship

```text
Team 1──* Match (home_team)
Team 1──* Match (away_team)
Match 1──* MatchEvent
```

## Team

| Field | Type | Constraints | Notes |
|-------|------|-------------|-------|
| id | bigint | PK | |
| name | string | NOT NULL | e.g., "Brazil" |
| country_code | string(3) | NOT NULL, UNIQUE | ISO 3166-1 alpha-3, e.g., "BRA" |
| flag_emoji | string | NOT NULL | Unicode flag for UI, e.g., "🇧🇷" |
| created_at | datetime | | |
| updated_at | datetime | | |

**Validations**: `name` presence; `country_code` format `/\A[A-Z]{3}\z/`

---

## Match

| Field | Type | Constraints | Notes |
|-------|------|-------------|-------|
| id | bigint | PK | |
| home_team_id | bigint | FK → teams, NOT NULL | |
| away_team_id | bigint | FK → teams, NOT NULL | |
| scheduled_at | datetime | NOT NULL | Kickoff time |
| status | enum | NOT NULL, default: `scheduled` | See state machine below |
| home_score | integer | NOT NULL, default: 0 | |
| away_score | integer | NOT NULL, default: 0 | |
| stage | string | NOT NULL | e.g., "Group A", "Round of 16" |
| venue | string | nullable | e.g., "MetLife Stadium" |
| current_minute | integer | NOT NULL, default: 0 | Match clock for live display |
| created_at | datetime | | |
| updated_at | datetime | | |

**Validations**:
- `home_team_id` ≠ `away_team_id`
- Scores ≥ 0
- `current_minute` between 0 and 120 (allows extra time)

### Status State Machine

```text
scheduled ──(kickoff)──► live ──(45')──► half_time ──(46')──► live ──(90'+)──► finished
```

| Status | Description |
|--------|-------------|
| `scheduled` | Not started; SSE connects but sends no live events |
| `live` | In play; simulation and SSE active |
| `half_time` | Break; SSE may send phase event, pauses minute advancement |
| `finished` | Final; SSE sends terminal `match_end` then closes |

**Transitions** enforced in `Match#transition_to!(new_status)` service method.

---

## MatchEvent

| Field | Type | Constraints | Notes |
|-------|------|-------------|-------|
| id | bigint | PK | Used as SSE `id` for Last-Event-ID replay |
| match_id | bigint | FK → matches, NOT NULL | |
| event_type | enum | NOT NULL | See event types below |
| minute | integer | NOT NULL | Match minute when event occurred |
| team_id | bigint | FK → teams, nullable | Null for neutral events (half_time, full_time) |
| player_name | string | nullable | Required for goal, cards, substitution |
| description | text | nullable | Human-readable, e.g., "GOAL! Vinícius Jr." |
| sequence | integer | NOT NULL | Per-match ordering; unique index (match_id, sequence) |
| created_at | datetime | | |

### Event Types (`event_type` enum)

| Value | Affects Score | Requires player | SSE `event:` name |
|-------|---------------|-----------------|-------------------|
| `kickoff` | No | No | `kickoff` |
| `goal` | Yes (+1) | Yes | `goal` |
| `yellow_card` | No | Yes | `yellow_card` |
| `red_card` | No | Yes | `red_card` |
| `substitution` | No | Yes | `substitution` |
| `half_time` | No | No | `half_time` |
| `full_time` | No | No | `full_time` |
| `match_end` | No | No | `match_end` |

**Validations**:
- `sequence` unique per match
- `minute` ≥ 0
- `player_name` required when `event_type` in `%i[goal yellow_card red_card substitution]`
- `team_id` required when `event_type` in `%i[goal yellow_card red_card substitution]`

**Side effects** (in `MatchEvent` creation service):
- `goal` → increment `home_score` or `away_score` on parent match
- `kickoff` → set match status to `live`
- `half_time` → set match status to `half_time`
- After half_time resume event or minute 46 kickoff → status back to `live`
- `match_end` → set match status to `finished`

---

## Seed Data (MVP)

| Match | Home | Away | Status | Purpose |
|-------|------|------|--------|---------|
| 1 | Brazil 🇧🇷 | France 🇫🇷 | `live` | Pre-populated events; actively simulatable |
| 2 | USA 🇺🇸 | Mexico 🇲🇽 | `scheduled` | Demo "not started" state |
| 3 | Germany 🇩🇪 | Spain 🇪🇸 | `finished` | Full historical timeline |
| 4 | Argentina 🇦🇷 | England 🏴󠁧󠁢󠁥󠁮󠁧󠁿 | `live` | Second live match for list variety |
| 5 | Japan 🇯🇵 | South Korea 🇰🇷 | `scheduled` | Upcoming fixture |

5 teams-minimum unique; reuse real country codes.

---

## Indexes

- `matches(status)` — filter live/upcoming/finished on home page
- `matches(scheduled_at)` — sort order
- `match_events(match_id, sequence)` — unique, timeline ordering
- `match_events(match_id, id)` — replay since Last-Event-ID
