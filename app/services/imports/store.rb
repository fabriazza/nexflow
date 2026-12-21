module Imports
  # Temporarily stores parsed import rows between preview and confirm.
  class Store
    class << self
      def dir
        Rails.root.join("tmp", "imports").tap { |path| FileUtils.mkdir_p(path) }
      end

      def save(user:, entries:, parse_errors:, format:)
        token = SecureRandom.hex(16)
        payload = {
          "user_id" => user.id,
          "format" => format,
          "entries" => entries,
          "parse_errors" => parse_errors
        }
        File.write(dir.join("#{token}.json"), payload.to_json)
        token
      end

      def load(token:, user:)
        return nil unless token.to_s.match?(/\A[0-9a-f]{32}\z/)

        path = dir.join("#{token}.json")
        return nil unless path.exist?

        payload = JSON.parse(File.read(path))
        return nil unless payload["user_id"] == user.id

        payload
      rescue JSON::ParserError
        nil
      end

      def delete(token)
        return unless token.to_s.match?(/\A[0-9a-f]{32}\z/)

        path = dir.join("#{token}.json")
        File.delete(path) if path.exist?
      end
    end
  end
end
