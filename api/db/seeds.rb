# frozen_string_literal: true

puts "Seeding World Cup matches..."

teams = {
  brazil: Team.find_or_create_by!(country_code: "BRA") { |t| t.name = "Brazil"; t.flag_emoji = "\u{1F1E7}\u{1F1F7}" },
  france: Team.find_or_create_by!(country_code: "FRA") { |t| t.name = "France"; t.flag_emoji = "\u{1F1EB}\u{1F1F7}" },
  usa: Team.find_or_create_by!(country_code: "USA") { |t| t.name = "USA"; t.flag_emoji = "\u{1F1FA}\u{1F1F8}" },
  mexico: Team.find_or_create_by!(country_code: "MEX") { |t| t.name = "Mexico"; t.flag_emoji = "\u{1F1F2}\u{1F1FD}" },
  germany: Team.find_or_create_by!(country_code: "GER") { |t| t.name = "Germany"; t.flag_emoji = "\u{1F1E9}\u{1F1EA}" },
  spain: Team.find_or_create_by!(country_code: "ESP") { |t| t.name = "Spain"; t.flag_emoji = "\u{1F1EA}\u{1F1F8}" },
  argentina: Team.find_or_create_by!(country_code: "ARG") { |t| t.name = "Argentina"; t.flag_emoji = "\u{1F1E6}\u{1F1F7}" },
  england: Team.find_or_create_by!(country_code: "ENG") { |t| t.name = "England"; t.flag_emoji = "\u{1F3CF}" },
  japan: Team.find_or_create_by!(country_code: "JPN") { |t| t.name = "Japan"; t.flag_emoji = "\u{1F1EF}\u{1F1F5}" },
  south_korea: Team.find_or_create_by!(country_code: "KOR") { |t| t.name = "South Korea"; t.flag_emoji = "\u{1F1F0}\u{1F1F7}" }
}

Match.destroy_all

Match.create!(
  home_team: teams[:japan],
  away_team: teams[:south_korea],
  scheduled_at: Time.current,
  status: :scheduled,
  stage: "SSE Demo",
  venue: "Demo Stadium",
  demo: true
)

live_match = Match.create!(
  home_team: teams[:brazil],
  away_team: teams[:france],
  scheduled_at: 2.hours.ago,
  status: :live,
  home_score: 1,
  away_score: 1,
  stage: "Group A",
  venue: "MetLife Stadium",
  current_minute: 34
)

[
  { event_type: :kickoff, minute: 0, description: "Kickoff! Brazil vs France" },
  { event_type: :goal, minute: 12, team: teams[:brazil], player_name: "Vinícius Jr.", description: "GOAL! Vinícius Jr. scores for Brazil" },
  { event_type: :goal, minute: 34, team: teams[:france], player_name: "Mbappé", description: "GOAL! Mbappé scores for France" }
].each_with_index do |attrs, index|
  live_match.match_events.create!(attrs.merge(sequence: index + 1))
end

Match.create!(
  home_team: teams[:usa],
  away_team: teams[:mexico],
  scheduled_at: 2.days.from_now,
  status: :scheduled,
  stage: "Group B",
  venue: "SoFi Stadium"
)

finished_match = Match.create!(
  home_team: teams[:germany],
  away_team: teams[:spain],
  scheduled_at: 3.days.ago,
  status: :finished,
  home_score: 2,
  away_score: 1,
  stage: "Group C",
  venue: "AT&T Stadium",
  current_minute: 90
)

[
  { event_type: :kickoff, minute: 0, description: "Kickoff! Germany vs Spain" },
  { event_type: :goal, minute: 19, team: teams[:germany], player_name: "Musiala", description: "GOAL! Musiala scores for Germany" },
  { event_type: :yellow_card, minute: 31, team: teams[:spain], player_name: "Pedri", description: "Yellow card for Pedri (Spain)" },
  { event_type: :goal, minute: 44, team: teams[:spain], player_name: "Morata", description: "GOAL! Morata scores for Spain" },
  { event_type: :half_time, minute: 45, description: "Half time — 1-1" },
  { event_type: :kickoff, minute: 46, description: "Second half begins" },
  { event_type: :substitution, minute: 62, team: teams[:germany], player_name: "Wirtz", description: "Substitution: Wirtz (Germany)" },
  { event_type: :goal, minute: 78, team: teams[:germany], player_name: "Havertz", description: "GOAL! Havertz scores for Germany" },
  { event_type: :full_time, minute: 90, description: "Full time — 2-1" },
  { event_type: :match_end, minute: 90, description: "Match ended — Final score 2-1" }
].each_with_index do |attrs, index|
  finished_match.match_events.create!(attrs.merge(sequence: index + 1))
end

live_match_2 = Match.create!(
  home_team: teams[:argentina],
  away_team: teams[:england],
  scheduled_at: 1.hour.ago,
  status: :live,
  home_score: 0,
  away_score: 0,
  stage: "Quarter-final",
  venue: "Hard Rock Stadium",
  current_minute: 18
)

live_match_2.match_events.create!(
  event_type: :kickoff,
  minute: 0,
  sequence: 1,
  description: "Kickoff! Argentina vs England"
)

Match.create!(
  home_team: teams[:mexico],
  away_team: teams[:brazil],
  scheduled_at: 5.days.from_now,
  status: :scheduled,
  stage: "Group B",
  venue: "NRG Stadium"
)

puts "Seeded #{Team.count} teams, #{Match.count} matches, #{MatchEvent.count} events."
puts "Demo match: GET /api/v1/matches/#{Match.demo_match.id} — POST .../simulate to start or rerun"
