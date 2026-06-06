json.extract! event, :id, :event_type, :minute, :player_name, :description, :sequence
if event.team
  json.team event.team, partial: "api/v1/teams/team", as: :team
else
  json.team nil
end
