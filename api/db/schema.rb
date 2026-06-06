# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_06_06_061036) do
  create_table "match_events", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "description", null: false
    t.integer "event_type", null: false
    t.integer "match_id", null: false
    t.integer "minute", null: false
    t.string "player_name"
    t.integer "sequence", null: false
    t.integer "team_id"
    t.datetime "updated_at", null: false
    t.index ["match_id", "id"], name: "index_match_events_on_match_id_and_id"
    t.index ["match_id", "sequence"], name: "index_match_events_on_match_id_and_sequence", unique: true
    t.index ["match_id"], name: "index_match_events_on_match_id"
    t.index ["team_id"], name: "index_match_events_on_team_id"
  end

  create_table "matches", force: :cascade do |t|
    t.integer "away_score", default: 0, null: false
    t.integer "away_team_id", null: false
    t.datetime "created_at", null: false
    t.integer "current_minute", default: 0, null: false
    t.boolean "demo", default: false, null: false
    t.integer "home_score", default: 0, null: false
    t.integer "home_team_id", null: false
    t.datetime "scheduled_at", null: false
    t.string "stage", null: false
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.string "venue"
    t.index ["away_team_id"], name: "index_matches_on_away_team_id"
    t.index ["demo"], name: "index_matches_on_demo"
    t.index ["home_team_id"], name: "index_matches_on_home_team_id"
    t.index ["scheduled_at"], name: "index_matches_on_scheduled_at"
    t.index ["status"], name: "index_matches_on_status"
  end

  create_table "teams", force: :cascade do |t|
    t.string "country_code", null: false
    t.datetime "created_at", null: false
    t.string "flag_emoji", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["country_code"], name: "index_teams_on_country_code", unique: true
  end

  add_foreign_key "match_events", "matches"
  add_foreign_key "match_events", "teams"
  add_foreign_key "matches", "teams", column: "away_team_id"
  add_foreign_key "matches", "teams", column: "home_team_id"
end
