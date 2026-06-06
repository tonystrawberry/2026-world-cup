"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import type { ConnectionState } from "@/components/ConnectionStatus";
import type { MatchEvent, MatchSummary, StreamEvent } from "@/lib/api";
import { getMatchEvents, streamUrl } from "@/lib/api";

type UseMatchStreamOptions = {
  enabled?: boolean;
};

const EMPTY_MATCH_STATE: Pick<MatchSummary, "home_score" | "away_score" | "status" | "current_minute"> = {
  home_score: 0,
  away_score: 0,
  status: "scheduled",
  current_minute: 0,
};

const EVENT_TYPES = [
  "kickoff",
  "goal",
  "yellow_card",
  "red_card",
  "substitution",
  "half_time",
  "full_time",
  "match_end",
] as const;

export function useMatchStream(
  matchId: number,
  initialMatch: MatchSummary,
  initialEvents: MatchEvent[],
  options: UseMatchStreamOptions = {},
) {
  const { enabled = true } = options;
  const [match, setMatch] = useState(initialMatch);
  const [events, setEvents] = useState<MatchEvent[]>(initialEvents);
  const [connectionState, setConnectionState] = useState<ConnectionState>(() =>
    shouldConnect(initialMatch, 0) ? "connecting" : "closed",
  );
  const [streamGeneration, setStreamGeneration] = useState(0);
  const seenIds = useRef(new Set(initialEvents.map((event) => event.id)));
  const terminalRef = useRef(initialMatch.status === "finished");

  const appendEvent = useCallback((payload: StreamEvent) => {
    if (seenIds.current.has(payload.id)) return;
    seenIds.current.add(payload.id);

    const event: MatchEvent = {
      id: payload.id,
      event_type: payload.event_type ?? payload.type,
      minute: payload.minute,
      team: payload.team ?? null,
      player_name: payload.player_name ?? null,
      description: payload.description,
      sequence: payload.sequence,
    };

    setEvents((current) =>
      [...current, event].sort((a, b) => a.sequence - b.sequence || a.id - b.id),
    );

    setMatch((current) => ({
      ...current,
      home_score: payload.home_score ?? current.home_score,
      away_score: payload.away_score ?? current.away_score,
      status: payload.status ?? current.status,
      current_minute: payload.minute ?? current.current_minute,
    }));
  }, []);

  const resetForSimulation = useCallback(() => {
    seenIds.current.clear();
    terminalRef.current = false;
    setEvents([]);
    setMatch((current) => ({ ...current, ...EMPTY_MATCH_STATE }));
    setStreamGeneration((value) => value + 1);
    setConnectionState("connecting");
  }, []);

  useEffect(() => {
    if (!enabled || !shouldConnect(initialMatch, streamGeneration)) {
      setConnectionState("closed");
      return;
    }

    const source = new EventSource(streamUrl(matchId, streamGeneration));
    setConnectionState("connecting");

    const closeStream = () => {
      terminalRef.current = true;
      source.close();
      setConnectionState("closed");
    };

    const handleMessage = (message: MessageEvent<string>) => {
      const payload = JSON.parse(message.data) as StreamEvent;
      appendEvent(payload);

      // Explicitly close after match_end so the browser does not auto-reconnect
      // (the server sends retry: 3000 which would otherwise loop forever).
      if (payload.type === "match_end") {
        closeStream();
      }
    };

    EVENT_TYPES.forEach((type) => {
      source.addEventListener(type, handleMessage);
    });

    source.onmessage = handleMessage;

    source.onopen = () => {
      if (!terminalRef.current) {
        setConnectionState("open");
      }
    };

    source.onerror = async () => {
      if (terminalRef.current) {
        source.close();
        setConnectionState("closed");
        return;
      }

      if (source.readyState === EventSource.CONNECTING) {
        setConnectionState("reconnecting");
        return;
      }

      if (source.readyState === EventSource.CLOSED) {
        source.close();

        try {
          const lastId = Math.max(0, ...Array.from(seenIds.current));
          const { events: missed } = await getMatchEvents(matchId, lastId || undefined);
          missed.forEach((event) => appendEvent(event as StreamEvent));

          if (missed.some((event) => event.event_type === "match_end")) {
            closeStream();
            return;
          }

          setConnectionState("closed");
        } catch {
          setConnectionState("error");
        }
      }
    };

    return () => {
      source.close();
    };
  }, [appendEvent, enabled, initialMatch, matchId, streamGeneration]);

  return { match, events, connectionState, resetForSimulation };
}

function shouldConnect(match: MatchSummary, streamGeneration: number) {
  if (match.status === "finished") {
    return match.demo && streamGeneration > 0;
  }

  if (match.demo) {
    return true;
  }

  return match.status !== "scheduled";
}
