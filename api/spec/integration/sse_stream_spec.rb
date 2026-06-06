# frozen_string_literal: true

require "rails_helper"

RSpec.describe "SSE match stream", type: :request do
  let!(:home) { Team.create!(name: "Brazil", country_code: "BRA", flag_emoji: "BR") }
  let!(:away) { Team.create!(name: "France", country_code: "FRA", flag_emoji: "FR") }

  def stream_headers(extra = {})
    { "Accept" => "text/event-stream" }.merge(extra)
  end

  it "includes retry field, content type, and replays existing events for finished matches" do
    match = Match.create!(
      home_team: home,
      away_team: away,
      scheduled_at: Time.current,
      status: :finished,
      stage: "Group A",
      home_score: 1,
      away_score: 0,
      current_minute: 90
    )

    kickoff = match.match_events.create!(event_type: :kickoff, minute: 0, sequence: 1, description: "Kickoff!")
    match.match_events.create!(event_type: :match_end, minute: 90, sequence: 2, description: "Final")

    get "/api/v1/matches/#{match.id}/stream", headers: stream_headers

    expect(response.headers["Content-Type"]).to include("text/event-stream")
    expect(response.body).to include("retry: 3000")
    expect(response.body).to include("event: kickoff")
    expect(response.body).to include("id: #{kickoff.id}")
    expect(response.body).to match(/data: \{.*"type":"kickoff"/)
    expect(response.body).to include("event: match_end")
  end

  it "replays only events after Last-Event-ID without duplicates" do
    match = Match.create!(
      home_team: home,
      away_team: away,
      scheduled_at: Time.current,
      status: :finished,
      stage: "Group A",
      home_score: 1,
      away_score: 0,
      current_minute: 90
    )

    kickoff = match.match_events.create!(event_type: :kickoff, minute: 0, sequence: 1, description: "Kickoff!")
    goal = match.match_events.create!(
      event_type: :goal,
      minute: 10,
      team: home,
      player_name: "Neymar",
      sequence: 2,
      description: "GOAL!"
    )
    match.match_events.create!(event_type: :match_end, minute: 90, sequence: 3, description: "Final")

    get "/api/v1/matches/#{match.id}/stream", headers: stream_headers("Last-Event-ID" => kickoff.id.to_s)

    expect(response.body).not_to include("id: #{kickoff.id}\ndata:")
    expect(response.body).to include("event: goal")
    expect(response.body).to include("id: #{goal.id}")
  end
end
