# frozen_string_literal: true

class MatchEvent < ApplicationRecord
  PLAYER_REQUIRED = %w[goal yellow_card red_card substitution].freeze
  TEAM_REQUIRED = PLAYER_REQUIRED

  belongs_to :match
  belongs_to :team, optional: true

  enum :event_type, {
    kickoff: 0,
    goal: 1,
    yellow_card: 2,
    red_card: 3,
    substitution: 4,
    half_time: 5,
    full_time: 6,
    match_end: 7
  }

  validates :minute, numericality: { greater_than_or_equal_to: 0 }
  validates :sequence, presence: true, uniqueness: { scope: :match_id }
  validates :description, presence: true
  validates :player_name, presence: true, if: -> { PLAYER_REQUIRED.include?(event_type) }
  validates :team, presence: true, if: -> { TEAM_REQUIRED.include?(event_type) }

  scope :after_id, ->(last_id) { where("match_events.id > ?", last_id.to_i) }
  scope :ordered, -> { order(:sequence, :id) }
end
