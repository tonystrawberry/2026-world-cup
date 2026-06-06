# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V1::Matches index", type: :request do
  let!(:home) { Team.create!(name: "Brazil", country_code: "BRA", flag_emoji: "BR") }
  let!(:away) { Team.create!(name: "France", country_code: "FRA", flag_emoji: "FR") }

  before do
    Match.create!(home_team: home, away_team: away, scheduled_at: 1.hour.ago, status: :live, stage: "Group A")
    Match.create!(home_team: away, away_team: home, scheduled_at: 1.day.from_now, status: :scheduled, stage: "Group B")
    Match.create!(home_team: home, away_team: away, scheduled_at: 2.days.ago, status: :finished, stage: "Group C", home_score: 2, away_score: 1)
  end

  describe "GET /api/v1/matches" do
    it "returns matches grouped by status" do
      demo = Match.create!(
        home_team: home,
        away_team: away,
        scheduled_at: Time.current,
        status: :scheduled,
        stage: "SSE Demo",
        demo: true
      )

      get "/api/v1/matches", headers: json_headers

      expect(response).to have_http_status(:ok)
      body = response.parsed_body
      expect(body["demo"]["id"]).to eq(demo.id)
      expect(body["live"].length).to eq(1)
      expect(body["scheduled"].length).to eq(1)
      expect(body["finished"].length).to eq(1)
    end
  end
end
