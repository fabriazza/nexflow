class SettingsController < ApplicationController
  before_action :authenticate_user!

  def show
  end

  def update
    if current_user.update(settings_params)
      session[:locale] = current_user.locale if current_user.locale_changed?
      redirect_to settings_path, notice: t("settings.saved")
    else
      render :show, status: :unprocessable_content
    end
  end

  def rotate_monitor_token
    current_user.rotate_monitor_token!
    flash[:monitor_token] = current_user.monitor_token
    redirect_to settings_path, notice: t("settings.monitor_rotated")
  end

  private

  def settings_params
    params.require(:user).permit(:full_name, :locale, :currency).tap do |attrs|
      attrs[:currency] = attrs[:currency].to_s.upcase if attrs[:currency].present?
    end
  end
end
