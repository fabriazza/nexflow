class IngestionSourcesController < ApplicationController
  before_action :authenticate_user!
  before_action :set_source, only: [ :show, :edit, :update, :destroy, :rotate_token ]

  def index
    @sources = current_user.ingestion_sources.order(:name)
    @events_counts = IngestionEvent.where(ingestion_source_id: @sources.select(:id)).group(:ingestion_source_id).count
  end

  def show
    @events = @source.ingestion_events.order(created_at: :desc).limit(50)
  end

  def new
    @source = current_user.ingestion_sources.build(kind: "rest")
  end

  def create
    attrs = source_attributes
    if attrs.nil?
      @source = current_user.ingestion_sources.build(kind: params.dig(:ingestion_source, :kind).presence || "rest")
      @source.errors.add(:config, "invalid JSON")
      render :new, status: :unprocessable_content
      return
    end

    @source = current_user.ingestion_sources.build(attrs)
    if @source.save
      if @source.token_possible?
        @source.generate_token!
        flash[:source_token] = @source.token
      end
      redirect_to ingestion_source_path(@source), notice: t("sources.created")
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    attrs = source_attributes
    if attrs && @source.update(attrs)
      redirect_to ingestion_source_path(@source), notice: t("sources.updated")
    else
      @source.errors.add(:config, "invalid JSON") unless attrs
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @source.destroy
    redirect_to ingestion_sources_path, notice: t("sources.deleted")
  end

  def rotate_token
    @source.generate_token!
    flash[:source_token] = @source.token
    redirect_to ingestion_source_path(@source), notice: t("sources.updated")
  end

  private

  def set_source
    @source = current_user.ingestion_sources.find(params[:id])
  end

  def source_attributes
    permitted = params.require(:ingestion_source).permit(:name, :kind, :enabled)
    attrs = permitted.to_h
    config_json = params.dig(:ingestion_source, :config_json).to_s
    if config_json.strip.present?
      begin
        config = JSON.parse(config_json)
        return nil unless config.is_a?(Hash)
        attrs[:config] = config
      rescue JSON::ParserError
        return nil
      end
    elsif params[:ingestion_source].key?(:config_json)
      attrs[:config] = {}
    end
    attrs
  end
end
