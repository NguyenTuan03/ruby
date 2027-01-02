require 'net/http'
require 'json'

class SlackNotifier
  def self.notify(text:, blocks: nil)
    url = ENV["SLACK_WEBHOOK_URL"] || Rails.application.credentials.dig(:slack, :webhook_url)
    return if url.blank?

    uri = URI.parse(url)
    payload = { text: text }
    payload[:blocks] = blocks if blocks.present?

    request = Net::HTTP::Post.new(uri, "Content-Type" => "application/json")
    request.body = payload.to_json

    Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 5) do |http|
      response = http.request(request)
      unless response.is_a?(Net::HTTPSuccess)
        Rails.logger.error("[SlackNotifier] Failed: #{response.code} - #{response.body}")
      end
    end
  rescue StandardError => e
    Rails.logger.error("[SlackNotifier] Error: #{e.message}")
  end
end