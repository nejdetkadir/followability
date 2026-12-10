# frozen_string_literal: true

module Followability
  # Base class for every error raised by followability.
  class Error < StandardError; end

  # Raised when the model is declared with invalid options.
  class ConfigurationError < Error; end

  # Raised by bang actions (+follow!+, +block!+, ...) when the action fails.
  # The failed {Result} is available through {#result}.
  class ActionError < Error
    attr_reader :result

    def initialize(result)
      @result = result
      super(result.message)
    end

    # @return [Symbol] the error code, for example +:blocked_by+
    def code
      result.error
    end
  end

  # The actor and the target are the same record.
  class SelfActionError < ActionError; end

  # The target is nil, not persisted, does not use followability, or cannot be followed.
  class InvalidTargetError < ActionError; end

  # A block between the two records prevents the action.
  class BlockedError < ActionError; end

  # The relationship the action would create already exists.
  class AlreadyExistsError < ActionError; end

  # The relationship the action would remove does not exist.
  class NotFoundError < ActionError; end
end
