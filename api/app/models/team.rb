# frozen_string_literal: true

class Team < ApplicationRecord
  has_many :home_matches, class_name: "Match", foreign_key: :home_team_id, inverse_of: :home_team
  has_many :away_matches, class_name: "Match", foreign_key: :away_team_id, inverse_of: :away_team
  has_many :match_events, dependent: :nullify

  validates :name, presence: true
  validates :country_code, presence: true, uniqueness: true, format: { with: /\A[A-Z]{3}\z/ }
  validates :flag_emoji, presence: true
end
