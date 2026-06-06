# frozen_string_literal: true

# In-process pub/sub for open SSE connections. Active Job runs on a separate
# thread, so we need a thread-safe registry rather than relying on the request
# lifecycle alone.
class MatchStreamRegistry
  class << self
    def subscribe(match_id)
      queue = Queue.new
      mutex.synchronize { subscribers[match_id] << queue }
      queue
    end

    def unsubscribe(match_id, queue)
      mutex.synchronize { subscribers[match_id]&.delete(queue) }
    end

    def publish(match_id, payload)
      targets = mutex.synchronize { subscribers[match_id]&.dup || [] }
      targets.each { |queue| queue << payload }
    end

    private

    def subscribers
      @subscribers ||= Hash.new { |hash, key| hash[key] = [] }
    end

    def mutex
      @mutex ||= Mutex.new
    end
  end
end
