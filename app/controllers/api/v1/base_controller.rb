module Api
  module V1
    class BaseController < ActionController::API
      before_action :authenticate_source!

      attr_reader :source

      rescue_from JSON::ParserError do
        render json: { error: "invalid JSON" }, status: :bad_request
      end

      private

      def authenticate_source!
        token = request.headers["Authorization"].to_s.sub(/\ABearer\s+/i, "").presence
        @source = IngestionSource.find_by_token(token)
        render json: { error: "unauthorized" }, status: :unauthorized unless @source
      end

      def parsed_body
        body = request.raw_post.to_s
        body.blank? ? {} : JSON.parse(body)
      end
    end
  end
end
