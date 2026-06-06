# frozen_string_literal: true

module Api
  module V1
    # SSE endpoint: keeps a long-lived HTTP connection open and pushes match events
    # to the browser as they happen. This is the core teaching artifact for SSE —
    # one-way server → client over standard HTTP.
    class StreamsController < BaseController
      include ActionController::Live

      HEARTBEAT_INTERVAL = 15
      POLL_INTERVAL = 0.2

      def show
        match = Match.includes(:home_team, :away_team, match_events: :team).find(params[:match_id])
        last_event_id = request.headers["Last-Event-ID"].to_i

        response.headers["Content-Type"] = "text/event-stream; charset=utf-8"
        response.headers["Cache-Control"] = "no-cache, no-transform"
        response.headers["Connection"] = "keep-alive"
        response.headers["X-Accel-Buffering"] = "no"

        stream = response.stream
        queue = MatchStreamRegistry.subscribe(match.id)

        stream.write(Sse::Formatter.retry_ms)

        replay_events(match, stream, last_event_id)

        if match.reload.finished?
          write_terminal_event(match, stream) if match.match_events.match_end.empty?
          stream.close
          return
        end

        next_heartbeat = Time.now + HEARTBEAT_INTERVAL

        loop do
          payload = wait_for_event(queue, stream, next_heartbeat)

          break if payload == :disconnect

          if payload.nil?
            stream.write(Sse::Formatter.heartbeat)
            next_heartbeat = Time.now + HEARTBEAT_INTERVAL
            next
          end

          sse_type = payload[:type].to_s
          stream.write(Sse::Formatter.event(sse_type, payload[:id], payload))

          if sse_type == "match_end"
            refreshed = match.reload
            write_terminal_event(refreshed, stream)
            break
          end
        end
      rescue ActionController::Live::ClientDisconnected
        # Client closed the tab or lost network — normal for SSE
      ensure
        MatchStreamRegistry.unsubscribe(match.id, queue) if defined?(match) && defined?(queue)
        stream.close unless stream.closed?
      end

      private

      def replay_events(match, stream, last_event_id)
        events = match.match_events.includes(:team).after_id(last_event_id).ordered
        refreshed = match.reload

        events.each do |event|
          payload = MatchEventBroadcaster.build_payload(refreshed, event)
          stream.write(Sse::Formatter.event(event.event_type, event.id, payload))
        end
      end

      def write_terminal_event(match, stream)
        payload = {
          type: "match_end",
          home_score: match.home_score,
          away_score: match.away_score,
          status: match.status
        }
        last_id = match.match_events.maximum(:id) || 0
        stream.write(Sse::Formatter.event("match_end", last_id, payload))
      end

      def wait_for_event(queue, stream, next_heartbeat)
        loop do
          return queue.pop(true) unless queue.empty?

          if Time.now >= next_heartbeat
            return nil
          end

          sleep POLL_INTERVAL
        end
      rescue ActionController::Live::ClientDisconnected
        :disconnect
      end
    end
  end
end
