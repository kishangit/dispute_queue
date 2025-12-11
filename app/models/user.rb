class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  enum :role, {
    read_only: 0,
    reviewer: 1,
    admin: 2
  }

  def time_zone_or_default
    time_zone.presence || "UTC"
  end
end
