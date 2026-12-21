class MonitorsController < ApplicationController
  skip_before_action :verify_authenticity_token, only: [ :show, :data, :manifest ]
  layout "monitor", only: [ :show ]

  before_action :set_monitor_headers
  before_action :set_monitor_user

  def show
    @token = params[:token]
    @snapshot = Monitors::Snapshot.new(@monitor_user, locale: monitor_locale).call
  end

  def data
    render json: Monitors::Snapshot.new(@monitor_user, locale: monitor_locale).call
  end

  def manifest
    render json: {
      name: "Nexflow Monitor",
      short_name: "Nexflow",
      description: I18n.t("monitors.title"),
      start_url: monitor_path(params[:token]),
      scope: "/monitor/",
      display: "fullscreen",
      orientation: "any",
      background_color: "#07080a",
      theme_color: "#07080a",
      icons: [
        { src: "/icon.png", type: "image/png", sizes: "512x512" },
        { src: "/icon.png", type: "image/png", sizes: "512x512", purpose: "maskable" }
      ]
    }
  end

  private

  def set_monitor_headers
    response.headers["Cache-Control"] = "no-store"
    response.headers["Referrer-Policy"] = "no-referrer"
    response.headers["X-Robots-Tag"] = "noindex, nofollow"
  end

  def set_monitor_user
    @monitor_user = User.find_by_monitor_token(params[:token])
    head :not_found unless @monitor_user
  end

  def monitor_locale
    locale = params[:locale].presence || @monitor_user&.locale || I18n.default_locale
    I18n.available_locales.include?(locale.to_sym) ? locale.to_sym : I18n.default_locale
  end
end
