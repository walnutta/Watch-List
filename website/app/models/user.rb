class User < ApplicationRecord
  has_many :ratings, dependent: :destroy
  validates :google_uid, presence: true
end
