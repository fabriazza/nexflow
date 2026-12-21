class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  around_action :switch_locale

  protected

  def switch_locale(&action)
    locale = requested_locale
    I18n.with_locale(locale, &action)
  end

  def requested_locale
    candidates = [ params[:locale], session[:locale], user_locale, I18n.default_locale ]
    candidates.map(&:presence).compact.map(&:to_sym).find { |l| I18n.available_locales.include?(l) } || I18n.default_locale
  end

  def user_locale
    current_user.locale if current_user.respond_to?(:locale)
  end
end
