import { MatchCard } from "@/components/MatchCard";
import { listMatches } from "@/lib/api";

export default async function HomePage() {
  const matches = await listMatches();

  return (
    <div className="space-y-10">
      <section>
        <p className="text-sm font-semibold uppercase tracking-widest text-emerald-400">Live feed</p>
        <h1 className="mt-2 text-4xl font-bold tracking-tight text-white">2026 World Cup</h1>
        <p className="mt-3 max-w-2xl text-lg text-slate-400">
          Watch match events stream in real time via Server-Sent Events — no page refresh required.
        </p>
      </section>

      {matches.demo && (
        <section className="rounded-2xl border border-emerald-500/30 bg-emerald-500/5 p-6">
          <h2 className="mb-2 text-xl font-semibold text-emerald-300">Try the SSE Demo</h2>
          <p className="mb-4 text-sm text-slate-400">
            Start and rerun a full match simulation to see Server-Sent Events in action.
          </p>
          <div className="max-w-md">
            <MatchCard match={matches.demo} />
          </div>
        </section>
      )}

      <MatchSection title="Live Now" matches={matches.live} empty="No live matches right now." />
      <MatchSection title="Upcoming" matches={matches.scheduled} empty="No upcoming matches." />
      <MatchSection title="Results" matches={matches.finished} empty="No finished matches." />
    </div>
  );
}

function MatchSection({
  title,
  matches,
  empty,
}: {
  title: string;
  matches: Awaited<ReturnType<typeof listMatches>>["live"];
  empty: string;
}) {
  return (
    <section>
      <h2 className="mb-4 text-xl font-semibold text-emerald-400">{title}</h2>
      {matches.length === 0 ? (
        <p className="text-slate-500">{empty}</p>
      ) : (
        <div className="grid gap-4 sm:grid-cols-2">
          {matches.map((match) => (
            <MatchCard key={match.id} match={match} />
          ))}
        </div>
      )}
    </section>
  );
}
