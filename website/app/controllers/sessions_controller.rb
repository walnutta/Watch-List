class SessionsController < ApplicationController
  def create
    auth = request.env["omniauth.auth"]
    return redirect_to root_path, alert: "Google sign-in could not be completed." unless
      auth&.provider == "google_oauth2" && auth.uid.present?

    user = User.create_or_find_by!(google_uid: auth.uid)
    user.update!(name: auth.info.name.to_s.first(100).presence)
    reset_session
    session[:user_id] = user.id
    redirect_to root_path
  end

  def destroy
    reset_session
    redirect_to root_path, status: :see_other
  end

  def failure
    redirect_to root_path, alert: "Google sign-in was canceled or could not be completed."
  end
end
