class NotesController < ApplicationController
  before_action :set_note, only: %i[edit update destroy]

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

  def destroy
    @note.destroy
    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to root_path }
    end
  end

  private

  def set_note
    @note = current_user.notes.find(params[:id])
  end

  def note_params
    params.require(:note).permit(:title, :body)
  end
end
