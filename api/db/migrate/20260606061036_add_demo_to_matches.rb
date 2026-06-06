class AddDemoToMatches < ActiveRecord::Migration[8.1]
  def change
    add_column :matches, :demo, :boolean, default: false, null: false
    add_index :matches, :demo
  end
end
