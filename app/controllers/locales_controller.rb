class LocalesController < ApplicationController
  def update
    locale = params[:locale].to_s
    if I18n.available_locales.include?(locale.to_sym)
      session[:locale] = locale
      current_user.update(locale: locale) if user_signed_in? && current_user.respond_to?(:locale=)
    end
    redirect_back fallback_location: root_path
  end
end
