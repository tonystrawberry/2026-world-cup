import type { EventType } from "@/lib/api";

const ICONS: Record<EventType, string> = {
  kickoff: "🏁",
  goal: "⚽",
  yellow_card: "🟨",
  red_card: "🟥",
  substitution: "🔄",
  half_time: "⏸️",
  full_time: "⏱️",
  match_end: "🏆",
};

export function EventIcon({ type }: { type: EventType }) {
  return (
    <span className="flex h-10 w-10 items-center justify-center rounded-full bg-slate-800 text-lg">
      {ICONS[type] ?? "•"}
    </span>
  );
}
