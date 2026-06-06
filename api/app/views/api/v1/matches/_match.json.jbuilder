json.extract! match, :id, :status, :scheduled_at, :home_score, :away_score, :stage, :venue, :current_minute, :demo
json.home_team match.home_team, partial: "api/v1/teams/team", as: :team
json.away_team match.away_team, partial: "api/v1/teams/team", as: :team
