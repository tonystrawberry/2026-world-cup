class CreateMatches < ActiveRecord::Migration[8.1]
  def change
    create_table :matches do |t|
      t.references :home_team, null: false, foreign_key: { to_table: :teams }
      t.references :away_team, null: false, foreign_key: { to_table: :teams }
      t.datetime :scheduled_at, null: false
      t.integer :status, null: false, default: 0
      t.integer :home_score, null: false, default: 0
      t.integer :away_score, null: false, default: 0
      t.string :stage, null: false
      t.string :venue
      t.integer :current_minute, null: false, default: 0

      t.timestamps
    end

    add_index :matches, :status
    add_index :matches, :scheduled_at
  end
end
