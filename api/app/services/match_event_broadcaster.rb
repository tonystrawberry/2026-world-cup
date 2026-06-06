# frozen_string_literal: true

class MatchEventBroadcaster
  EVENT_NAME = "match_event.created"

  def self.broadcast(match, event)
    payload = build_payload(match, event)
    ActiveSupport::Notifications.instrument(EVENT_NAME, match_id: match.id, payload: payload)
    MatchStreamRegistry.publish(match.id, payload)
    payload
  end

  def self.build_payload(match, event)
    {
      type: event.event_type,
      event_type: event.event_type,
      id: event.id,
      minute: event.minute,
      sequence: event.sequence,
      team: if event.team
              {
                id: event.team.id,
                name: event.team.name,
                country_code: event.team.country_code,
                flag_emoji: event.team.flag_emoji
              }
            end,
      player_name: event.player_name,
      description: event.description,
      home_score: match.home_score,
      away_score: match.away_score,
      status: match.status
    }
  end
end
