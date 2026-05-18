module Settings
  class LabelsController < ApplicationController
    before_action :set_label, only: %i[update destroy]

    def index
      @labels = current_user.labels_in_use
    end

    def update
      new_name = params.require(:tag).permit(:name).fetch(:name).to_s.strip

      if new_name.blank?
        render_unprocessable("Name can't be blank")
        return
      end

      if new_name != @label.name && other_label_with_name?(new_name)
        render_unprocessable("A label named '#{new_name}' already exists")
        return
      end

      @label.update!(name: new_name)
      respond_to do |format|
        format.turbo_stream { render :update }
        format.html         { redirect_to settings_labels_path, notice: "Label renamed." }
      end
    end

    def destroy
      affected_count = current_user.notes.tagged_with(@label.name, on: :labels).count

      if params[:confirmed] == "1"
        ActsAsTaggableOn::Tagging
          .where(tag: @label, taggable_type: "Note", taggable_id: current_user.notes.select(:id))
          .destroy_all
        @label.destroy if @label.reload.taggings.empty?
        respond_to do |format|
          format.turbo_stream { render turbo_stream: turbo_stream.remove(label_row_id(@label)) }
          format.html         { redirect_to settings_labels_path, notice: "Label deleted." }
        end
      else
        @affected_count = affected_count
        @labels = current_user.labels_in_use
        respond_to do |format|
          format.turbo_stream { render :confirm_destroy }
          format.html         { render :index }
        end
      end
    end

    private

    def set_label
      @label = current_user.labels_in_use.find_by!(name: params[:name])
    end

    def other_label_with_name?(name)
      current_user.labels_in_use.exists?(name: name)
    end

    def label_row_id(label)
      ActionView::RecordIdentifier.dom_id(label, :row)
    end
    helper_method :label_row_id

    def render_unprocessable(message)
      @error = message
      respond_to do |format|
        format.turbo_stream { render :update, status: :unprocessable_content }
        format.html         { redirect_to settings_labels_path, alert: message }
      end
    end
  end
end
