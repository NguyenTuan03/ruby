class SlackNotificationJob < ApplicationJob
  queue_as :default
  retry_on Net::OpenTimeout, Net::ReadTimeout, wait: 5.seconds, attempts: 3

  def perform(text:, blocks: nil)
    SlackNotifier.notify(text: text, blocks: blocks)
  end
end
