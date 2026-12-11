class CreateUsersAndRatings < ActiveRecord::Migration[7.2]
  def change
    create_table :users do |table|
      table.string :google_uid, null: false
      table.string :name
      table.timestamps
    end
    add_index :users, :google_uid, unique: true

    create_table :ratings do |table|
      table.references :user, null: false, foreign_key: true
      table.integer :movie_id, null: false
      table.string :movie_title, null: false
      table.integer :half_stars, null: false
      table.timestamps
    end
    add_index :ratings, [:user_id, :movie_id], unique: true
    add_check_constraint :ratings, "half_stars BETWEEN 1 AND 10", name: "ratings_half_stars"
  end
end
