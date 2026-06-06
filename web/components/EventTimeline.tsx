"use client";

import { useEffect, useRef } from "react";
import type { MatchEvent } from "@/lib/api";
import { EventIcon } from "@/components/EventIcon";

export function EventTimeline({ events }: { events: MatchEvent[] }) {
  const bottomRef = useRef<HTMLDivElement>(null);
  const lastEventId = events.at(-1)?.id;

  useEffect(() => {
    bottomRef.current?.scrollIntoView({ behavior: "smooth", block: "end" });
  }, [lastEventId]);

  if (events.length === 0) {
    return (
      <p className="rounded-xl border border-dashed border-slate-700 p-8 text-center text-slate-400">
        Waiting for match events…
      </p>
    );
  }

  return (
    <ol className="space-y-4">
      {events.map((event) => (
        <li
          key={`${event.id}-${event.sequence}`}
          className="flex gap-4 rounded-xl border border-slate-800 bg-slate-900/60 p-4"
        >
          <EventIcon type={event.event_type} />
          <div className="min-w-0 flex-1">
            <div className="flex items-center gap-2">
              <span className="text-sm font-semibold text-emerald-400">{event.minute}&apos;</span>
              <span className="text-xs uppercase tracking-wide text-slate-500">
                {event.event_type.replace("_", " ")}
              </span>
            </div>
            <p className="mt-1 text-slate-100">{event.description}</p>
            {event.team && (
              <p className="mt-1 text-sm text-slate-400">
                {event.team.flag_emoji} {event.team.name}
              </p>
            )}
          </div>
        </li>
      ))}
      <div ref={bottomRef} aria-hidden="true" />
    </ol>
  );
}
