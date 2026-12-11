class ApplicationController < ActionController::Base
  protect_from_forgery with: :exception
  before_action :prevent_account_page_caching
  helper_method :current_user, :google_configured?

  private

  def current_user
    return @current_user if defined?(@current_user)

    @current_user = User.find_by(id: session[:user_id]) if session[:user_id]
  end

  def require_user
    redirect_to root_path, alert: "Sign in to save ratings." unless current_user
  end

  def prevent_account_page_caching
    response.headers["Cache-Control"] = "no-store" if current_user
  end

  def google_configured?
    ENV["GOOGLE_CLIENT_ID"].present? && ENV["GOOGLE_CLIENT_SECRET"].present?
  end
end
