"use client";

import Link from "next/link";
import type { MatchSummary } from "@/lib/api";

const STATUS_BADGE: Record<MatchSummary["status"], string> = {
  scheduled: "bg-slate-700 text-slate-200",
  live: "bg-emerald-500/20 text-emerald-300",
  half_time: "bg-amber-500/20 text-amber-200",
  finished: "bg-slate-700 text-slate-300",
};

export function MatchCard({ match }: { match: MatchSummary }) {
  return (
    <Link
      href={`/matches/${match.id}`}
      className="block rounded-xl border border-slate-800 bg-slate-900/70 p-5 transition hover:border-emerald-500/40 hover:bg-slate-900"
    >
      <div className="mb-3 flex items-center justify-between gap-2">
        <span className="text-xs uppercase tracking-wide text-slate-400">{match.stage}</span>
        <div className="flex items-center gap-2">
          {match.demo && (
            <span className="rounded-full bg-emerald-500/20 px-2 py-0.5 text-xs font-semibold uppercase text-emerald-300">
              Demo
            </span>
          )}
          <span className={`rounded-full px-2 py-0.5 text-xs font-semibold uppercase ${STATUS_BADGE[match.status]}`}>
            {match.status.replace("_", " ")}
          </span>
        </div>
      </div>
      <div className="flex items-center justify-between gap-4">
        <div className="text-center">
          <p className="text-2xl">{match.home_team.flag_emoji}</p>
          <p className="mt-1 text-sm font-medium">{match.home_team.name}</p>
        </div>
        <p className="text-2xl font-bold tabular-nums">
          {match.status === "scheduled" ? "vs" : `${match.home_score} - ${match.away_score}`}
        </p>
        <div className="text-center">
          <p className="text-2xl">{match.away_team.flag_emoji}</p>
          <p className="mt-1 text-sm font-medium">{match.away_team.name}</p>
        </div>
      </div>
    </Link>
  );
}
