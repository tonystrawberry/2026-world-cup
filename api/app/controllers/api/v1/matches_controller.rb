# frozen_string_literal: true

module Api
  module V1
    class MatchesController < BaseController
      def index
        @demo = Match.includes(:home_team, :away_team).demo.first
        @live = Match.includes(:home_team, :away_team).where(demo: false).live.order(scheduled_at: :desc)
        @scheduled = Match.includes(:home_team, :away_team).where(demo: false).scheduled.order(scheduled_at: :asc)
        @finished = Match.includes(:home_team, :away_team).where(demo: false).finished.order(scheduled_at: :desc)
      end

      def show
        @match = Match.includes(:home_team, :away_team).find(params[:id])
      end
    end
  end
end
