require "net/http"
require "json"

class SlackNotifier
  class DeliveryError < StandardError; end

  # Để lỗi đi lên SlackNotificationJob, nhờ vậy `retry_on` mới hoạt động.
  def self.notify(text:, blocks: nil)
    url = ENV["SLACK_WEBHOOK_URL"] || Rails.application.credentials.dig(:slack, :webhook_url)
    return if url.blank?

    uri = URI.parse(url)
    payload = { text: text }
    payload[:blocks] = blocks if blocks.present?

    request = Net::HTTP::Post.new(uri, "Content-Type" => "application/json")
    request.body = payload.to_json

    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 5) do |http|
      http.request(request)
    end
    return if response.is_a?(Net::HTTPSuccess)

    raise DeliveryError, "Slack responded #{response.code}: #{response.body}"
  end
end
