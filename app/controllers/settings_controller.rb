class SettingsController < ApplicationController
  THEME_PRESETS = %w[auto light dark sepia ocean forest rose].freeze

  def show
  end

  def theme
    new_theme = params[:theme].to_s

    unless THEME_PRESETS.include?(new_theme)
      redirect_to settings_path, alert: "Unknown theme.", status: :unprocessable_content
      return
    end

    current_user.update!(theme: new_theme)
    cookies.permanent[:theme] = { value: new_theme, same_site: :lax }
    redirect_to settings_path, notice: "Theme updated."
  end

  def password
    if current_user.authenticate(params[:current_password].to_s)
      if current_user.update(password_params)
        # Keep this session alive; sign out anywhere else.
        current_user.sessions.where.not(id: Current.session.id).destroy_all
        redirect_to settings_path, notice: "Password updated. Other sessions were signed out."
      else
        flash.now[:alert] = current_user.errors.full_messages.to_sentence
        render :show, status: :unprocessable_content
      end
    else
      flash.now[:alert] = "Current password is incorrect."
      render :show, status: :unprocessable_content
    end
  end

  def export
    notes = current_user.notes.where(deleted_at: nil).order(:created_at)
    payload = {
      exported_at: Time.current.iso8601,
      user_email: current_user.email_address,
      notes: notes.map { |n| export_row(n) }
    }
    send_data payload.to_json,
      filename: "notes-export-#{Date.current}.json",
      type: :json,
      disposition: "attachment"
  end

  def destroy_account
    if params[:confirm_email].to_s.strip.downcase == current_user.email_address
      user = current_user
      terminate_session
      user.destroy!
      redirect_to sign_up_path, notice: "Your account and notes have been deleted."
    else
      flash.now[:alert] = "Email confirmation did not match."
      render :show, status: :unprocessable_content
    end
  end

  private

  def password_params
    params.permit(:password, :password_confirmation)
  end

  def export_row(note)
    {
      title: note.title,
      body: note.body,
      pinned_at: note.pinned_at&.iso8601,
      archived_at: note.archived_at&.iso8601,
      labels: note.label_list.to_a,
      created_at: note.created_at.iso8601,
      updated_at: note.updated_at.iso8601
    }
  end
end
