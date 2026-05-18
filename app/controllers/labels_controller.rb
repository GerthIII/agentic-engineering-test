class LabelsController < ApplicationController
  def show
    @label_name = params[:name].to_s
    unless current_user.labels_in_use.exists?(name: @label_name)
      raise ActiveRecord::RecordNotFound, "label '#{@label_name}' not found"
    end

    notes = current_user.notes.active.tagged_with(@label_name, on: :labels)
    @pinned   = notes.pinned.pinned_first
    @unpinned = notes.unpinned.recent
  end
end
