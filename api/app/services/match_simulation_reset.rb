# frozen_string_literal: true

class MatchSimulationReset
  def self.call(match)
    new(match).call
  end

  def initialize(match)
    @match = match
  end

  def call
    Match.transaction do
      @match.match_events.destroy_all
      @match.update!(
        status: :scheduled,
        home_score: 0,
        away_score: 0,
        current_minute: 0
      )
    end

    @match.reload
  end
end
