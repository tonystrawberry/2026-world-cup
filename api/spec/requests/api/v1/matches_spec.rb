# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::V1::Matches", type: :request do
  let!(:home) { Team.create!(name: "Brazil", country_code: "BRA", flag_emoji: "BR") }
  let!(:away) { Team.create!(name: "France", country_code: "FRA", flag_emoji: "FR") }
  let!(:match) do
    Match.create!(
      home_team: home,
      away_team: away,
      scheduled_at: Time.current,
      status: :live,
      home_score: 1,
      away_score: 0,
      stage: "Group A",
      current_minute: 20
    )
  end

  before do
    match.match_events.create!(
      event_type: :kickoff,
      minute: 0,
      sequence: 1,
      description: "Kickoff!"
    )
    match.match_events.create!(
      event_type: :goal,
      minute: 12,
      team: home,
      player_name: "Neymar",
      sequence: 2,
      description: "GOAL!"
    )
  end

  describe "GET /api/v1/matches/:id" do
    it "returns match details" do
      get "/api/v1/matches/#{match.id}", headers: json_headers

      expect(response).to have_http_status(:ok)
      body = response.parsed_body
      expect(body["home_team"]["name"]).to eq("Brazil")
      expect(body["away_team"]["name"]).to eq("France")
      expect(body["home_score"]).to eq(1)
      expect(body["status"]).to eq("live")
    end
  end

  describe "GET /api/v1/matches/:id/events" do
    it "returns ordered events" do
      get "/api/v1/matches/#{match.id}/events", headers: json_headers

      expect(response).to have_http_status(:ok)
      events = response.parsed_body["events"]
      expect(events.length).to eq(2)
      expect(events.first["event_type"]).to eq("kickoff")
      expect(events.last["event_type"]).to eq("goal")
    end

    it "filters events since_id" do
      first_id = match.match_events.first.id
      get "/api/v1/matches/#{match.id}/events", headers: json_headers, params: { since_id: first_id }

      events = response.parsed_body["events"]
      expect(events.length).to eq(1)
      expect(events.first["event_type"]).to eq("goal")
    end
  end
end
