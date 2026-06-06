# frozen_string_literal: true

module Api
  module V1
    class MatchEventsController < BaseController
      def index
        @match = Match.find(params[:match_id])
        @events = @match.match_events.includes(:team).ordered
        @events = @events.after_id(params[:since_id]) if params[:since_id].present?
      end
    end
  end
end
