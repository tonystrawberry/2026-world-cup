# frozen_string_literal: true

class SimulateMatchJob < ApplicationJob
  queue_as :default

  def perform(match_id)
    MatchSimulator.run(match_id)
  end
end
