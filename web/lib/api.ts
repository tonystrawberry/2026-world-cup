const API_URL = process.env.NEXT_PUBLIC_API_URL ?? "http://localhost:3001";

export type Team = {
  id: number;
  name: string;
  country_code: string;
  flag_emoji: string;
};

export type MatchStatus = "scheduled" | "live" | "half_time" | "finished";

export type MatchSummary = {
  id: number;
  home_team: Team;
  away_team: Team;
  status: MatchStatus;
  scheduled_at: string;
  home_score: number;
  away_score: number;
  stage: string;
  current_minute: number;
  venue?: string | null;
  demo?: boolean;
};

export type EventType =
  | "kickoff"
  | "goal"
  | "yellow_card"
  | "red_card"
  | "substitution"
  | "half_time"
  | "full_time"
  | "match_end";

export type MatchEvent = {
  id: number;
  event_type: EventType;
  minute: number;
  team: Team | null;
  player_name: string | null;
  description: string;
  sequence: number;
};

export type StreamEvent = {
  type: EventType;
  id: number;
  minute: number;
  sequence: number;
  team: Team | null;
  player_name: string | null;
  description: string;
  home_score: number;
  away_score: number;
  status: MatchStatus;
  event_type?: EventType;
};

export type MatchList = {
  demo: MatchSummary | null;
  live: MatchSummary[];
  scheduled: MatchSummary[];
  finished: MatchSummary[];
};

async function fetchJson<T>(path: string): Promise<T> {
  const response = await fetch(`${API_URL}${path}`, { cache: "no-store" });
  if (!response.ok) {
    throw new Error(`API error: ${response.status}`);
  }
  return response.json() as Promise<T>;
}

export function getMatch(id: number): Promise<MatchSummary> {
  return fetchJson<MatchSummary>(`/api/v1/matches/${id}`);
}

export function getMatchEvents(id: number, sinceId?: number): Promise<{ events: MatchEvent[] }> {
  const query = sinceId ? `?since_id=${sinceId}` : "";
  return fetchJson<{ events: MatchEvent[] }>(`/api/v1/matches/${id}/events${query}`);
}

export function listMatches(): Promise<MatchList> {
  return fetchJson<MatchList>("/api/v1/matches");
}

export function streamUrl(matchId: number, generation = 0): string {
  const base = `${API_URL}/api/v1/matches/${matchId}/stream`;
  return generation > 0 ? `${base}?gen=${generation}` : base;
}

export async function startSimulation(
  matchId: number,
  options: { reset?: boolean } = {},
): Promise<void> {
  const query = options.reset ? "?reset=true" : "";
  const response = await fetch(`${API_URL}/api/v1/matches/${matchId}/simulate${query}`, {
    method: "POST",
  });
  if (!response.ok) {
    throw new Error(`Simulation failed: ${response.status}`);
  }
}
