module Notes
  class TasksController < ApplicationController
    def update
      note  = current_user.notes.find(params[:note_id])
      index = Integer(params[:id])
      raise ArgumentError, "negative index" if index.negative?

      Notes::ToggleTask.new(note: note, index: index).call
      render turbo_stream: turbo_stream.replace(
        ActionView::RecordIdentifier.dom_id(note),
        partial: "notes/note",
        locals: { note: note }
      )
    rescue ArgumentError, TypeError
      head :unprocessable_content
    end
  end
end
