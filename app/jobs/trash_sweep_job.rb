class TrashSweepJob < ApplicationJob
  queue_as :default

  RETENTION_DAYS = 7

  def perform
    Note.where(arel_deleted_before(RETENTION_DAYS.days.ago)).delete_all
  end

  private

  def arel_deleted_before(cutoff)
    Note.arel_table[:deleted_at].lt(cutoff)
  end
end
