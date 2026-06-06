# frozen_string_literal: true

module Sse
  class Formatter
    def self.retry_ms(milliseconds = 3000)
      "retry: #{milliseconds}\n\n"
    end

    def self.event(event_name, id, data)
      payload = data.is_a?(String) ? data : data.to_json
      <<~SSE
        event: #{event_name}
        id: #{id}
        data: #{payload}

      SSE
    end

    def self.heartbeat
      ": keepalive\n\n"
    end
  end
end
