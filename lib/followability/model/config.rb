# frozen_string_literal: true

module Followability
  module Model
    # The options a model declared with +followability+.
    class Config
      attr_reader :base_class, :friendship, :counter_cache

      def initialize(base_class:, can_follow:, friendship:, counter_cache:)
        raise ConfigurationError, 'counter_cache is not available yet' if counter_cache

        @base_class = base_class
        @can_follow = Array(can_follow || base_class).freeze
        @friendship = friendship ? true : false
        @counter_cache = counter_cache ? true : false
      end

      alias friendship? friendship
      alias counter_cache? counter_cache

      # @return [Boolean] whether records of +klass+ may be followed
      def can_follow?(klass)
        can_follow_names.include?(klass.polymorphic_name)
      end

      # @return [Array<String>] the polymorphic names of the followable types
      def can_follow_names
        @can_follow.map { |type| Model.resolve_type(type).polymorphic_name }.uniq
      end
    end
  end
end
