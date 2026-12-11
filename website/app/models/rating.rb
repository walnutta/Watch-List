class Rating < ApplicationRecord
  belongs_to :user
  validates :movie_title, presence: true
  validates :half_stars, inclusion: { in: 1..10 }
end
