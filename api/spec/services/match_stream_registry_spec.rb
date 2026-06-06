# frozen_string_literal: true

require "rails_helper"

RSpec.describe MatchStreamRegistry do
  it "delivers published payloads to subscribers" do
    queue = described_class.subscribe(42)

    described_class.publish(42, { type: "goal", id: 1 })

    expect(queue.pop(true)).to eq({ type: "goal", id: 1 })
  end

  it "does not deliver payloads to unsubscribed queues" do
    queue = described_class.subscribe(42)
    described_class.unsubscribe(42, queue)

    described_class.publish(42, { type: "goal", id: 1 })

    expect(queue).to be_empty
  end
end
