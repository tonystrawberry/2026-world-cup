import { getMatch, getMatchEvents } from "@/lib/api";
import { MatchDetail } from "./MatchDetail";
import { notFound } from "next/navigation";

export default async function MatchPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const matchId = Number(id);

  if (Number.isNaN(matchId)) {
    notFound();
  }

  try {
    const [match, { events }] = await Promise.all([getMatch(matchId), getMatchEvents(matchId)]);

    return (
      <div>
        <h1 className="mb-6 text-2xl font-bold">Match Timeline</h1>
        <MatchDetail matchId={matchId} initialMatch={match} initialEvents={events} />
      </div>
    );
  } catch {
    notFound();
  }
}
