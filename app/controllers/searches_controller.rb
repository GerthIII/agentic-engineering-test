class SearchesController < ApplicationController
  SCOPES = %w[active archive trash].freeze

  def show
    @q     = params[:q].to_s.strip
    @scope = SCOPES.include?(params[:scope]) ? params[:scope] : "active"

    if @q.blank?
      @notes = Note.none
      return
    end

    base = current_user.notes.public_send(scope_method)
    text_ids  = base.search_by_text(@q).select(:id)
    label_ids = base
      .joins(taggings: :tag)
      .where("tags.name ILIKE ?", "%#{ActiveRecord::Base.sanitize_sql_like(@q)}%")
      .select(:id)

    @notes = current_user.notes
      .where(id: text_ids).or(current_user.notes.where(id: label_ids))
      .order(updated_at: :desc)
  end

  private

  def scope_method
    case @scope
    when "archive" then :archived
    when "trash"   then :trashed
    else                :active
    end
  end
end
