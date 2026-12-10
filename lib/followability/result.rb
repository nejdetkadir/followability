# frozen_string_literal: true

module Followability
  # The outcome of an action such as +follow+ or +block+.
  #
  # A Result is always truthy: check {#success?}, not the object itself.
  #
  #   result = alice.follow(bob)
  #   result.success?     # => true
  #   result.status       # => :following or :requested
  #   result.relationship # => #<Followability::Relationship ...>
  class Result
    # Error code => exception class raised by bang actions.
    ERROR_CLASSES = {
      self: SelfActionError,
      invalid_target: InvalidTargetError,
      not_followable: InvalidTargetError,
      blocked: BlockedError,
      blocked_by: BlockedError,
      already_following: AlreadyExistsError,
      already_requested: AlreadyExistsError,
      already_blocking: AlreadyExistsError,
      already_muting: AlreadyExistsError,
      not_following: NotFoundError,
      no_request: NotFoundError,
      not_follower: NotFoundError,
      not_blocking: NotFoundError,
      not_muting: NotFoundError,
      record_invalid: ActionError
    }.freeze

    # Every error code an action can return.
    ERRORS = ERROR_CLASSES.keys.freeze

    # @return [Symbol] the action that was performed, for example +:follow+
    attr_reader :action
    # @return [Symbol, nil] the outcome on success, for example +:following+ or +:requested+
    attr_reader :status
    # @return [Symbol, nil] the error code on failure, see {ERRORS}
    attr_reader :error
    # @return [Followability::Relationship, nil] the created, updated or destroyed row
    attr_reader :relationship
    # @return [ActiveRecord::Base] the record that performed the action
    attr_reader :actor
    # @return [Object] the record the action was performed on
    attr_reader :target
    # @return [Symbol, nil] the event published for this result
    attr_reader :event

    # Builds a successful result.
    # @api private
    def self.success(action:, status:, actor:, target:, relationship: nil, event: nil)
      new(action:, status:, actor:, target:, relationship:, event:)
    end

    # Builds a failed result.
    # @raise [ArgumentError] for an unknown error code
    # @api private
    def self.failure(action:, error:, actor:, target:, relationship: nil)
      raise ArgumentError, "unknown followability error: #{error.inspect}" unless ERROR_CLASSES.key?(error)

      new(action:, error:, actor:, target:, relationship:)
    end

    def initialize(action:, actor:, target:, status: nil, error: nil, relationship: nil, event: nil)
      @action = action
      @status = status
      @error = error
      @actor = actor
      @target = target
      @relationship = relationship
      @event = event
      freeze
    end

    def success?
      error.nil?
    end

    def failure?
      !success?
    end

    # @return [String, nil] the translated error message, or nil on success
    def message
      return if success?

      I18n.t(error, scope: 'followability.errors', actor: label(actor), target: label(target))
    end

    # @return [Followability::ActionError] the error a bang action raises for this result
    def to_error
      ERROR_CLASSES.fetch(error).new(self)
    end

    # Publishes {#event} once every surrounding transaction has committed.
    # @api private
    def publish
      return self if failure? || event.nil?

      payload = { actor:, target:, relationship: }
      ActiveRecord.after_all_transactions_commit { Followability.instrument(event, payload) }
      self
    end

    # @return [String] a short summary, for example
    #   +#<Followability::Result action=:follow status=:following>+
    def inspect
      outcome = success? ? "status=#{status.inspect}" : "error=#{error.inspect}"
      "#<#{self.class.name} action=#{action.inspect} #{outcome}>"
    end

    private

    # The lowercase human model name, for example "user" or "company".
    def label(record)
      return 'record' if record.nil?
      return record.class.model_name.human.downcase if record.class.respond_to?(:model_name)

      record.class.name.to_s.downcase
    end
  end
end
