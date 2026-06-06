# frozen_string_literal: true

module Api
  module V1
    class SimulationsController < BaseController
      def create
        match = Match.find(params[:match_id])
        reset = ActiveModel::Type::Boolean.new.cast(params.fetch(:reset, match.demo?))

        if match.finished? && !match.demo?
          return render json: { error: "Match already finished" }, status: :unprocessable_entity
        end

        if reset
          MatchSimulationReset.call(match)
          match.reload
        end

        SimulateMatchJob.perform_later(match.id)

        render json: {
          message: reset ? "Simulation reset and started" : "Simulation started",
          match_id: match.id,
          reset: reset
        }, status: :accepted
      end
    end
  end
end
