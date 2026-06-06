# frozen_string_literal: true

class Match < ApplicationRecord
  belongs_to :home_team, class_name: "Team"
  belongs_to :away_team, class_name: "Team"
  has_many :match_events, -> { order(:sequence) }, dependent: :destroy, inverse_of: :match

  enum :status, { scheduled: 0, live: 1, half_time: 2, finished: 3 }

  scope :demo, -> { where(demo: true) }

  def self.demo_match
    demo.first!
  end

  validates :scheduled_at, presence: true
  validates :stage, presence: true
  validates :home_score, :away_score, numericality: { greater_than_or_equal_to: 0 }
  validates :current_minute, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 120 }
  validate :teams_must_differ

  VALID_TRANSITIONS = {
    "scheduled" => %w[live],
    "live" => %w[half_time finished],
    "half_time" => %w[live finished],
    "finished" => []
  }.freeze

  def transition_to!(new_status)
    new_status = new_status.to_s
    current = status
    allowed = VALID_TRANSITIONS.fetch(current, [])

    unless allowed.include?(new_status)
      raise ArgumentError, "Cannot transition from #{current} to #{new_status}"
    end

    update!(status: new_status)
  end

  def streamable?
    !finished?
  end

  private

  def teams_must_differ
    return if home_team_id.blank? || away_team_id.blank?

    errors.add(:away_team, "must differ from home team") if home_team_id == away_team_id
  end
end
