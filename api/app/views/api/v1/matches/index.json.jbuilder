json.demo @demo, partial: "api/v1/matches/match", as: :match
json.live @live, partial: "api/v1/matches/match", as: :match
json.scheduled @scheduled, partial: "api/v1/matches/match", as: :match
json.finished @finished, partial: "api/v1/matches/match", as: :match
