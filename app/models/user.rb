class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :notes, dependent: :destroy

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  validates :email_address, presence: true, uniqueness: true,
    format: { with: URI::MailTo::EMAIL_REGEXP }

  # Distinct tags attached to any of this user's notes in the :labels context.
  # acts-as-taggable-on stores tags globally; this scopes them per-user via taggings.
  def labels_in_use
    ActsAsTaggableOn::Tag
      .joins(:taggings)
      .where(taggings: {
        taggable_type: "Note",
        taggable_id: notes.select(:id),
        context: "labels"
      })
      .distinct
      .order(:name)
  end
end
