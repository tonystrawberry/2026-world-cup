"use client";

import { ConnectionStatus } from "@/components/ConnectionStatus";
import { EventTimeline } from "@/components/EventTimeline";
import { MatchHeader } from "@/components/MatchHeader";
import { useMatchStream } from "@/hooks/useMatchStream";
import type { MatchEvent, MatchSummary } from "@/lib/api";
import { startSimulation } from "@/lib/api";
import { useState } from "react";

export function MatchDetail({
  matchId,
  initialMatch,
  initialEvents,
}: {
  matchId: number;
  initialMatch: MatchSummary;
  initialEvents: MatchEvent[];
}) {
  const isDemo = initialMatch.demo;
  const { match, events, connectionState, resetForSimulation } = useMatchStream(
    matchId,
    initialMatch,
    initialEvents,
    { enabled: true },
  );
  const [simulating, setSimulating] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const hasEvents = events.length > 0;
  const canSimulate = isDemo || (match.status !== "finished" && match.status !== "scheduled");
  const buttonLabel = isDemo
    ? hasEvents || match.status === "finished"
      ? "Rerun simulation"
      : "Start simulation"
    : "Run simulation";

  async function handleSimulate() {
    setSimulating(true);
    setError(null);

    try {
      // Reset on the server first, then reconnect locally so we don't replay stale events.
      await startSimulation(matchId, { reset: isDemo });
      if (isDemo) {
        resetForSimulation();
      }
    } catch {
      setError("Could not start simulation. Is the API running?");
    } finally {
      setSimulating(false);
    }
  }

  return (
    <div className="space-y-6">
      {isDemo && (
        <div className="rounded-xl border border-emerald-500/30 bg-emerald-500/10 p-4 text-sm text-emerald-100">
          <p className="font-semibold text-emerald-300">SSE Demo Match</p>
          <p className="mt-1 text-emerald-100/80">
            Start or rerun the full match simulation to watch events stream in via Server-Sent Events.
            Each rerun clears the timeline and plays from kickoff again.
          </p>
        </div>
      )}

      <div className="flex flex-wrap items-center justify-between gap-3">
        {isDemo || match.status === "live" || match.status === "half_time" ? (
          <ConnectionStatus state={connectionState} />
        ) : (
          <ConnectionStatus state="closed" />
        )}

        {canSimulate && (
          <button
            type="button"
            onClick={handleSimulate}
            disabled={simulating}
            className="rounded-lg bg-emerald-600 px-4 py-2 text-sm font-medium text-white hover:bg-emerald-500 disabled:opacity-50"
          >
            {simulating ? "Starting…" : buttonLabel}
          </button>
        )}
      </div>

      {error && (
        <p className="rounded-lg border border-red-500/30 bg-red-500/10 px-4 py-3 text-sm text-red-200">
          {error}
        </p>
      )}

      <MatchHeader match={match} />
      <EventTimeline events={events} />
    </div>
  );
}
