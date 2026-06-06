# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V1::Simulations", type: :request do
  let!(:home) { Team.create!(name: "Japan", country_code: "JPN", flag_emoji: "JP") }
  let!(:away) { Team.create!(name: "South Korea", country_code: "KOR", flag_emoji: "KR") }
  let!(:demo_match) do
    Match.create!(
      home_team: home,
      away_team: away,
      scheduled_at: Time.current,
      status: :finished,
      home_score: 2,
      away_score: 1,
      stage: "SSE Demo",
      demo: true,
      current_minute: 90
    )
  end

  before do
    demo_match.match_events.create!(event_type: :kickoff, minute: 0, sequence: 1, description: "Kickoff")
    demo_match.match_events.create!(event_type: :match_end, minute: 90, sequence: 2, description: "Final")
  end

  describe "POST /api/v1/matches/:match_id/simulate" do
    it "resets and restarts a demo match" do
      expect {
        post "/api/v1/matches/#{demo_match.id}/simulate", headers: json_headers
      }.to have_enqueued_job(SimulateMatchJob).with(demo_match.id)

      expect(response).to have_http_status(:accepted)
      expect(response.parsed_body["reset"]).to eq(true)

      demo_match.reload
      expect(demo_match.status).to eq("scheduled")
      expect(demo_match.home_score).to eq(0)
      expect(demo_match.match_events.count).to eq(0)
    end
  end
end
