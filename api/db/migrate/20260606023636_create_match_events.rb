class CreateMatchEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :match_events do |t|
      t.references :match, null: false, foreign_key: true
      t.integer :event_type, null: false
      t.integer :minute, null: false
      t.references :team, foreign_key: true
      t.string :player_name
      t.text :description, null: false
      t.integer :sequence, null: false

      t.timestamps
    end

    add_index :match_events, %i[match_id sequence], unique: true
    add_index :match_events, %i[match_id id]
  end
end
