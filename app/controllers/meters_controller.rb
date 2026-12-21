class MetersController < ApplicationController
  before_action :authenticate_user!
  before_action :set_meter, only: [ :edit, :update, :destroy, :show ]

  def index
    @meters = current_user.meters.includes(:utility_type).order(:name)
    @readings_counts = current_user.consumptions.group(:meter_id).count
  end

  def show
    @recent_consumptions = @meter.consumptions.order(recorded_at: :desc).limit(10)
    @readings_count = @meter.consumptions.count
  end

  def new
    @meter = current_user.meters.build
    @utility_types = UtilityType.order(:name)
  end

  def create
    @meter = current_user.meters.build(meter_params)
    if @meter.save
      redirect_to meters_path, notice: t("meters.created")
    else
      @utility_types = UtilityType.order(:name)
      render :new, status: :unprocessable_content
    end
  end

  def edit
    @utility_types = UtilityType.order(:name)
  end

  def update
    if @meter.update(meter_params)
      redirect_to meters_path, notice: t("meters.updated")
    else
      @utility_types = UtilityType.order(:name)
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @meter.destroy
    redirect_to meters_path, notice: t("meters.deleted")
  end

  private

  def set_meter
    @meter = current_user.meters.find_by!(slug: params[:id])
  end

  def meter_params
    params.require(:meter).permit(:name, :slug, :utility_type_id, :reading_mode, :unit, :active)
  end
end
