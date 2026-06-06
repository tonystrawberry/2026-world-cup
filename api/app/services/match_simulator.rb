# frozen_string_literal: true

class MatchSimulator
  SIMULATION_STEPS = [
    { event_type: :kickoff, minute: 0 },
    { event_type: :goal, minute: 12, player: "Minamino", team: :home },
    { event_type: :yellow_card, minute: 28, player: "Son", team: :away },
    { event_type: :goal, minute: 34, player: "Hwang", team: :away },
    { event_type: :half_time, minute: 45 },
    { event_type: :kickoff, minute: 46, description: "Second half begins" },
    { event_type: :substitution, minute: 58, player: "Kubo", team: :home },
    { event_type: :goal, minute: 67, player: "Mitoma", team: :home },
    { event_type: :yellow_card, minute: 78, player: "Kim", team: :away },
    { event_type: :full_time, minute: 90 },
    { event_type: :match_end, minute: 90 }
  ].freeze

  def self.run(match_id)
    new(Match.find(match_id)).run
  end

  def initialize(match)
    @match = match
  end

  def run
    return if @match.finished?

    @match.update!(status: :live) if @match.scheduled?

    home = @match.home_team
    away = @match.away_team

    SIMULATION_STEPS.each do |step|
      break if @match.reload.finished?

      team = pick_team(step, home, away)

      MatchEventCreator.call(
        match: @match,
        event_type: step[:event_type],
        minute: step[:minute],
        team: team,
        player_name: step[:player],
        description: step[:description]
      )

      sleep 2 unless Rails.env.test?
    end
  end

  private

  def pick_team(step, home, away)
    return nil if %i[kickoff half_time full_time match_end].include?(step[:event_type])

    case step[:team]
    when :home then home
    when :away then away
    end
  end
end
