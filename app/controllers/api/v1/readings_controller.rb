module Api
  module V1
    class ReadingsController < BaseController
      def create
        payload = parsed_body
        entries = extract_entries(payload)
        if entries.empty?
          render json: { error: "no readings provided" }, status: :bad_request
          return
        end

        result = Ingestion::ReadingUpserter.new(user: source.user, source: source).call(entries, raw_payload: payload)
        status = if result.errors.any? && result.accepted.zero? && result.duplicates.zero?
          :unprocessable_content
        else
          :ok
        end
        render json: result.to_h, status: status
      end

      private

      def extract_entries(payload)
        case payload
        when Array
          payload
        when Hash
          if payload["readings"].is_a?(Array)
            payload["readings"]
          elsif payload.key?("value") && (payload.key?("meter") || payload.key?("meter_id"))
            [ payload ]
          else
            []
          end
        else
          []
        end
      end
    end
  end
end
