import type { MatchSummary } from "@/lib/api";

const STATUS_LABELS: Record<MatchSummary["status"], string> = {
  scheduled: "Scheduled",
  live: "Live",
  half_time: "Half Time",
  finished: "Full Time",
};

export function MatchHeader({ match }: { match: MatchSummary }) {
  const isLive = match.status === "live" || match.status === "half_time";

  return (
    <header className="rounded-2xl border border-slate-800 bg-slate-900/80 p-6">
      <div className="mb-4 flex items-center justify-between gap-4">
        <p className="text-sm uppercase tracking-widest text-slate-400">{match.stage}</p>
        <span
          className={`rounded-full px-3 py-1 text-xs font-semibold uppercase ${
            isLive ? "bg-emerald-500/20 text-emerald-300" : "bg-slate-700 text-slate-300"
          }`}
        >
          {STATUS_LABELS[match.status]}
          {isLive ? ` · ${match.current_minute}'` : ""}
        </span>
      </div>

      <div className="grid grid-cols-[1fr_auto_1fr] items-center gap-4">
        <div className="text-center sm:text-right">
          <p className="text-3xl">{match.home_team.flag_emoji}</p>
          <p className="mt-2 text-lg font-semibold">{match.home_team.name}</p>
        </div>

        <div className="text-center">
          <p className="text-4xl font-bold tabular-nums">
            {match.home_score} – {match.away_score}
          </p>
          {match.venue && <p className="mt-2 text-sm text-slate-400">{match.venue}</p>}
        </div>

        <div className="text-center sm:text-left">
          <p className="text-3xl">{match.away_team.flag_emoji}</p>
          <p className="mt-2 text-lg font-semibold">{match.away_team.name}</p>
        </div>
      </div>
    </header>
  );
}
