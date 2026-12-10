# frozen_string_literal: true

module Followability
  # Events published through ActiveSupport::Notifications, as "<name>.followability".
  EVENTS = %i[
    follow
    follow_requested
    follow_request_accepted
    follow_request_declined
    follow_request_cancelled
    unfollow
    follower_removed
    block
    unblock
    mute
    unmute
  ].freeze

  # Suffix of every notification name, as in "follow.followability".
  EVENT_NAMESPACE = 'followability'

  class << self
    # Subscribes to one followability event, or to all of them when +event+ is nil.
    #
    #   Followability.subscribe(:follow_requested) do |event|
    #     event.payload # => { actor:, target:, relationship: }
    #   end
    #
    # @return the subscriber, to pass to ActiveSupport::Notifications.unsubscribe
    def subscribe(event = nil, &)
      ActiveSupport::Notifications.subscribe(event_pattern(event), &)
    end

    # @return [String] the full notification name, for example "follow.followability"
    def event_name(event)
      raise ArgumentError, "unknown followability event: #{event.inspect}" unless EVENTS.include?(event)

      "#{event}.#{EVENT_NAMESPACE}"
    end

    # Publishes an event; called by {Result#publish}.
    # @api private
    def instrument(event, payload)
      ActiveSupport::Notifications.instrument(event_name(event), payload)
    end

    private

    def event_pattern(event)
      event.nil? ? /\.#{EVENT_NAMESPACE}\z/o : event_name(event.to_sym)
    end
  end
end
