class TariffsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_tariff, only: [ :edit, :update, :destroy ]
  before_action :set_utility_types, only: [ :new, :create, :edit, :update ]

  def index
    @tariffs = current_user.tariffs.includes(:utility_type).order(effective_from: :desc)
  end

  def new
    @tariff = current_user.tariffs.build(currency: current_user.currency, effective_from: Date.current, price_per_unit: 0, fixed_charge_monthly: 0)
  end

  def create
    attrs = tariff_attributes
    if attrs.nil?
      @tariff = current_user.tariffs.build(tariff_fallback_attrs)
      @tariff.errors.add(:tier_brackets, :invalid)
      render :new, status: :unprocessable_content
      return
    end

    @tariff = current_user.tariffs.build(attrs)
    if @tariff.save
      redirect_to tariffs_path, notice: t("tariffs.created")
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    attrs = tariff_attributes
    if attrs && @tariff.update(attrs)
      redirect_to tariffs_path, notice: t("tariffs.updated")
    else
      @tariff.errors.add(:tier_brackets, :invalid) unless attrs
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @tariff.destroy
    redirect_to tariffs_path, notice: t("tariffs.deleted")
  end

  private

  def set_tariff
    @tariff = current_user.tariffs.find(params[:id])
  end

  def set_utility_types
    @utility_types = UtilityType.order(:name)
  end

  def tariff_attributes
    permitted = params.require(:tariff).permit(:name, :utility_type_id, :currency, :price_per_unit, :fixed_charge_monthly, :effective_from, :effective_to)
    attrs = permitted.to_h
    attrs[:currency] = attrs[:currency].to_s.upcase if attrs[:currency].present?

    tiers_json = params.dig(:tariff, :tier_brackets_json).to_s
    if tiers_json.strip.present?
      begin
        tiers = JSON.parse(tiers_json)
        return nil unless tiers.is_a?(Array)
        attrs[:tier_brackets] = tiers
      rescue JSON::ParserError
        return nil
      end
    elsif params[:tariff].key?(:tier_brackets_json)
      attrs[:tier_brackets] = []
    end

    attrs
  end

  def tariff_fallback_attrs
    params.require(:tariff).permit(:name, :utility_type_id, :currency, :price_per_unit, :fixed_charge_monthly, :effective_from, :effective_to).to_h
  end
end
