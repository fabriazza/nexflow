class ConsumptionsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_consumption, only: [ :show, :edit, :update, :destroy ]
  before_action :set_meters, only: [ :index, :new, :edit, :create, :update ]

  PER_PAGE = 50

  def index
    @utility_types = UtilityType.order(:name)
    scope = filtered_consumptions
    @total_count = scope.count
    @page = [ params[:page].to_i, 1 ].max
    @total_pages = [ (@total_count.to_f / PER_PAGE).ceil, 1 ].max
    @consumptions = scope.order(recorded_at: :desc, created_at: :desc)
                        .offset((@page - 1) * PER_PAGE)
                        .limit(PER_PAGE)

    respond_to do |format|
      format.html
      format.csv do
        rows = scope.order(recorded_at: :desc)
        send_data csv_export(rows), filename: "nexflow-readings-#{Date.current.iso8601}.csv", type: "text/csv"
      end
      format.json do
        rows = scope.order(recorded_at: :desc)
        render json: rows.map { |c| { meter: c.meter.slug, at: c.recorded_at.iso8601, value: c.value.to_f, unit: c.unit, source: c.source } }
      end
    end
  end

  def show
  end

  def new
    @consumption = current_user.consumptions.build(recorded_at: Time.current, meter: @meters.first)
  end

  def create
    @consumption = current_user.consumptions.build(consumption_params)
    if @consumption.save
      redirect_to consumption_path(@consumption), notice: t("readings.created")
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @consumption.update(consumption_params)
      redirect_to consumption_path(@consumption), notice: t("readings.updated")
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @consumption.destroy
    redirect_to consumptions_path, notice: t("readings.deleted")
  end

  def monthly_summary
    consumptions = current_user.consumptions
    monthly_data = Consumption.monthly_summary_data(consumptions)

    render json: Consumption.format_monthly_summary(monthly_data)
  end

  private

  def csv_export(rows)
    require "csv"
    CSV.generate do |csv|
      csv << [ "meter", "recorded_at", "value", "unit", "source" ]
      rows.each do |c|
        csv << [ c.meter.slug, c.recorded_at.iso8601, c.value.to_s("F"), c.unit, c.source ]
      end
    end
  end

  def filtered_consumptions
    scope = current_user.consumptions.includes(meter: :utility_type)
                     .by_utility_type(params[:utility_type_id])
                     .from_date(params[:start_date])
                     .to_date(params[:end_date])
    if params[:meter_id].present?
      meter_ids = current_user.meters.where(id: params[:meter_id]).select(:id)
      scope = scope.where(meter_id: meter_ids)
    end
    scope
  end

  def set_consumption
    @consumption = current_user.consumptions.find(params[:id])
  end

  def set_meters
    @meters = current_user.meters.includes(:utility_type).order(:name)
  end

  def consumption_params
    permitted = params.require(:consumption).permit(:meter_id, :value, :recorded_at)
    if permitted[:meter_id].present?
      permitted[:meter_id] = current_user.meters.find_by(id: permitted[:meter_id])&.id
    end
    permitted
  end
end
