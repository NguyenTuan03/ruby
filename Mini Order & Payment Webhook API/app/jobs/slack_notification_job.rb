class SlackNotificationJob < ApplicationJob
  queue_as :default
  retry_on Net::OpenTimeout, Net::ReadTimeout, Errno::ECONNREFUSED, SocketError,
           SlackNotifier::DeliveryError, wait: 5.seconds, attempts: 3

  def perform(text:, blocks: nil)
    SlackNotifier.notify(text: text, blocks: blocks)
  end
end
