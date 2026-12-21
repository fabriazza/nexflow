module Api
  module V1
    class MetersController < BaseController
      def index
        meters = source.user.meters.includes(:utility_type).order(:name).map do |meter|
          {
            id: meter.id,
            slug: meter.slug,
            name: meter.name,
            utility: meter.utility_type.slug,
            unit: meter.unit,
            reading_mode: meter.reading_mode,
            active: meter.active,
            last_recorded_at: meter.last_recorded_at&.iso8601,
            last_value: meter.last_value&.to_f
          }
        end
        render json: { meters: meters }
      end
    end
  end
end
