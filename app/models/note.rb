class Note < ApplicationRecord
  include PgSearch::Model

  belongs_to :user
  acts_as_taggable_on :labels

  validate :title_or_body_present

  scope :active,        -> { where(archived_at: nil, deleted_at: nil) }
  scope :archived,      -> { where.not(archived_at: nil).where(deleted_at: nil) }
  scope :trashed,       -> { where.not(deleted_at: nil) }
  scope :pinned,        -> { where.not(pinned_at: nil) }
  scope :unpinned,      -> { where(pinned_at: nil) }
  scope :recent,        -> { order(updated_at: :desc) }
  scope :pinned_first,  -> { order(Arel.sql("pinned_at DESC NULLS LAST, updated_at DESC")) }

  pg_search_scope :search_by_text,
    against: [ :title, :body ],
    using: { tsearch: { tsvector_column: "search_vector", dictionary: "english" } }

  def pinned?    = pinned_at.present?
  def archived?  = archived_at.present?
  def trashed?   = deleted_at.present?

  private

  def title_or_body_present
    return if title.present? || body.present?
    errors.add(:base, "must have a title or body")
  end
end
