# frozen_string_literal: true

class MatchEventCreator
  def self.call(match:, event_type:, minute:, team: nil, player_name: nil, description: nil)
    new(match).call(event_type:, minute:, team:, player_name:, description:)
  end

  def initialize(match)
    @match = match
  end

  def call(event_type:, minute:, team: nil, player_name: nil, description: nil)
    event = nil

    Match.transaction do
      sequence = @match.match_events.maximum(:sequence).to_i + 1
      description ||= default_description(event_type, team, player_name)

      event = @match.match_events.create!(
        event_type: event_type,
        minute: minute,
        team: team,
        player_name: player_name,
        description: description,
        sequence: sequence
      )

      apply_side_effects!(event)
      @match.update!(current_minute: minute) if minute > @match.current_minute
    end

    MatchEventBroadcaster.broadcast(@match.reload, event)
    event
  end

  private

  def apply_side_effects!(event)
    case event.event_type
    when "kickoff"
      if @match.scheduled?
        @match.transition_to!(:live)
      elsif @match.half_time?
        @match.transition_to!(:live)
      end
    when "goal"
      increment_score!(event.team)
    when "half_time"
      @match.transition_to!(:half_time) if @match.live?
    when "match_end"
      @match.transition_to!(:finished) unless @match.finished?
    end
  end

  def increment_score!(team)
    if team.id == @match.home_team_id
      @match.increment!(:home_score)
    elsif team.id == @match.away_team_id
      @match.increment!(:away_score)
    end
  end

  def default_description(event_type, team, player_name)
    case event_type
    when "kickoff"
      "Kickoff! #{@match.home_team.name} vs #{@match.away_team.name}"
    when "goal"
      "GOAL! #{player_name} scores for #{team.name}"
    when "yellow_card"
      "Yellow card for #{player_name} (#{team.name})"
    when "red_card"
      "Red card for #{player_name} (#{team.name})"
    when "substitution"
      "Substitution: #{player_name} (#{team.name})"
    when "half_time"
      "Half time — #{@match.home_score}-#{@match.away_score}"
    when "full_time"
      "Full time — #{@match.home_score}-#{@match.away_score}"
    when "match_end"
      "Match ended — Final score #{@match.home_score}-#{@match.away_score}"
    else
      event_type.to_s.humanize
    end
  end
end
