# SSE Event Stream Contract

**Endpoint**: `GET /api/v1/matches/:id/stream`  
**Content-Type**: `text/event-stream; charset=utf-8`

## Connection

### Request Headers (client → server)

| Header | When | Purpose |
|--------|------|---------|
| `Accept` | Always | `text/event-stream` |
| `Last-Event-ID` | Reconnect | Browser sends automatically; server replays events with `id > Last-Event-ID` |

### Response Headers (server → client)

```http
Content-Type: text/event-stream; charset=utf-8
Cache-Control: no-cache, no-transform
Connection: keep-alive
X-Accel-Buffering: no
Access-Control-Allow-Origin: http://localhost:3000
```

## Wire Format

Each SSE message follows the [WHATWG SSE spec](https://html.spec.whatwg.org/multipage/server-sent-events.html):

```text
event: <event_type>
id: <match_event.id>
data: <JSON payload>

```

- Blank line (`\n\n`) terminates each message
- Heartbeat (every 15s): `: keepalive\n\n` (comment line, ignored by client)

### Initial `retry` hint

Sent once at stream start:

```text
retry: 3000

```

Client reconnects after 3 seconds on connection drop.

## Named Events

| SSE `event:` | When emitted | JSON `type` field |
|--------------|--------------|-------------------|
| `kickoff` | Match starts | `kickoff` |
| `goal` | Goal scored | `goal` |
| `yellow_card` | Booking | `yellow_card` |
| `red_card` | Sending off | `red_card` |
| `substitution` | Player sub | `substitution` |
| `half_time` | Half-time whistle | `half_time` |
| `full_time` | 90 min whistle (if extra time follows, match stays live) | `full_time` |
| `match_end` | Final whistle; stream closes after this event | `match_end` |
| `score_update` | After any score change | `score_update` |
| `status_update` | Match status transition | `status_update` |

## JSON Payload (`data:` field)

### Match event (goal, cards, etc.)

```json
{
  "type": "goal",
  "id": 42,
  "minute": 67,
  "sequence": 8,
  "team": { "id": 1, "name": "Brazil", "country_code": "BRA", "flag_emoji": "🇧🇷" },
  "player_name": "Vinícius Jr.",
  "description": "GOAL! Vinícius Jr. scores for Brazil",
  "home_score": 2,
  "away_score": 1
}
```

### Score update (derived, may accompany goal)

```json
{
  "type": "score_update",
  "home_score": 2,
  "away_score": 1,
  "minute": 67
}
```

### Status update

```json
{
  "type": "status_update",
  "status": "half_time",
  "minute": 45
}
```

### Match end (terminal)

```json
{
  "type": "match_end",
  "home_score": 3,
  "away_score": 1,
  "status": "finished"
}
```

After `match_end`, server closes the stream.

## Connection Lifecycle by Match Status

| Match status | Stream behavior |
|--------------|-----------------|
| `scheduled` | Stream opens, sends `retry: 3000`, heartbeats only until kickoff |
| `live` | Replay missed events (if `Last-Event-ID`), then live events |
| `half_time` | Replay + live; may receive `status_update` |
| `finished` | Replay all events if needed, send `match_end`, close stream |

## Replay on Connect (FR-010)

1. Client connects (or reconnects with `Last-Event-ID: N`)
2. Server queries `MatchEvent.where(match_id: id).where("id > ?", last_id).order(:id)`
3. Server emits each as SSE message in order
4. Server subscribes to live notifications for new events
5. If match already `finished` after replay, emit `match_end` and close

## Example Stream (abbreviated)

```text
retry: 3000

event: kickoff
id: 1
data: {"type":"kickoff","id":1,"minute":0,"sequence":1,"description":"Kickoff! Brazil vs France","home_score":0,"away_score":0}

event: goal
id: 5
data: {"type":"goal","id":5,"minute":23,"sequence":2,"team":{"id":1,"name":"Brazil","country_code":"BRA","flag_emoji":"🇧🇷"},"player_name":"Neymar","description":"GOAL! Neymar scores for Brazil","home_score":1,"away_score":0}

: keepalive

event: match_end
id: 12
data: {"type":"match_end","home_score":2,"away_score":1,"status":"finished"}

```

## Frontend Integration

```typescript
const es = new EventSource(`${API_URL}/api/v1/matches/${id}/stream`);

es.addEventListener("goal", (e: MessageEvent) => {
  const event = JSON.parse(e.data);
  // append to timeline
});

es.addEventListener("match_end", () => {
  es.close();
});

es.onerror = () => {
  // EventSource auto-reconnects; show "Reconnecting…" UI
};
```

## Test Assertions (integration spec)

- Response content-type is `text/event-stream`
- First bytes include `retry: 3000`
- Each event block contains `event:`, `id:`, `data:` lines
- `data` parses as valid JSON
- Reconnect with `Last-Event-ID` does not duplicate events
- `match_end` closes connection within 1 second
