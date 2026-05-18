class NotesController < ApplicationController
  STATE_ACTIONS = %i[edit update destroy pin unpin archive unarchive restore destroy_permanently].freeze

  before_action :set_note, only: STATE_ACTIONS

  def index
    @pinned   = current_user.notes.active.pinned.pinned_first
    @unpinned = current_user.notes.active.unpinned.recent
    @new_note = current_user.notes.new
  end

  def create
    @note = current_user.notes.new(note_params)
    if @note.save
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to root_path }
      end
    else
      respond_to do |format|
        format.turbo_stream { render :create, status: :unprocessable_content }
        format.html { redirect_to root_path, alert: @note.errors.full_messages.to_sentence }
      end
    end
  end

  def edit
  end

  def update
    @note.assign_attributes(note_params)

    if @note.title.blank? && @note.body.blank?
      @note.destroy
      respond_to do |format|
        format.turbo_stream { render :destroy }
        format.html         { redirect_to root_path }
      end
      return
    end

    if @note.save
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to root_path }
      end
    else
      respond_to do |format|
        format.turbo_stream { render :edit, status: :unprocessable_content }
        format.html { redirect_to root_path, alert: @note.errors.full_messages.to_sentence }
      end
    end
  end

  # Soft-delete from the regular UI. Hard-delete only happens on empty-on-blur
  # (handled in #update) and via #destroy_permanently from the trash view.
  def destroy
    @note.update!(deleted_at: Time.current)
    respond_with_remove
  end

  def pin
    @note.update!(pinned_at: Time.current)
    respond_with_move(from: "unpinned-notes", to: "pinned-notes")
  end

  def unpin
    @note.update!(pinned_at: nil)
    respond_with_move(from: "pinned-notes", to: "unpinned-notes")
  end

  def archive
    @note.update!(archived_at: Time.current)
    respond_with_remove
  end

  def unarchive
    @note.update!(archived_at: nil)
    respond_with_remove
  end

  def restore
    @note.update!(deleted_at: nil)
    respond_with_remove
  end

  def destroy_permanently
    @note.destroy
    respond_with_remove
  end

  def archived
    @notes = current_user.notes.archived.recent
    @view  = :archive
    render :list
  end

  def trashed
    @notes = current_user.notes.trashed.recent
    @view  = :trash
    render :list
  end

  def empty_trash
    current_user.notes.trashed.delete_all
    redirect_to trash_path, notice: "Trash emptied."
  end

  private

  def set_note
    @note = current_user.notes.find(params[:id])
  end

  def note_params
    params.require(:note).permit(:title, :body, :label_list)
  end

  def respond_with_remove
    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.remove(@note) }
      format.html         { redirect_to root_path }
    end
  end

  def respond_with_move(from:, to:)
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: [
          turbo_stream.remove(@note),
          turbo_stream.prepend(to, partial: "notes/note", locals: { note: @note })
        ]
      end
      format.html { redirect_to root_path }
    end
  end
end
