module Api
  module V1
    class IngestController < BaseController
      skip_before_action :authenticate_source!

      def create
        token = params[:token].to_s
        @source = IngestionSource.find_by_token(token)
        unless @source
          render json: { error: "unauthorized" }, status: :unauthorized
          return
        end

        unless @source.token_possible?
          render json: { error: "source kind #{@source.kind} does not accept push payloads" }, status: :unprocessable_content
          return
        end

        payload = parsed_body
        entries = Ingestion::WebhookParser.new(@source).call(payload)
        result = Ingestion::ReadingUpserter.new(user: @source.user, source: @source).call(entries, raw_payload: payload)
        status = if result.errors.any? && result.accepted.zero? && result.duplicates.zero?
          :unprocessable_content
        else
          :ok
        end
        render json: result.to_h, status: status
      end
    end
  end
end
