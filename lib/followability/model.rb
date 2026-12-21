# frozen_string_literal: true

require_relative 'model/config'
require_relative 'model/associations'
require_relative 'model/readers'
require_relative 'model/predicates'
require_relative 'model/operation'
require_relative 'model/actions'
require_relative 'model/scopes'
require_relative 'model/counter_cache'

module Followability
  # Everything a model gets from the +followability+ macro.
  module Model
    # Extended into ActiveRecord::Base.
    module Macro
      # @return [Boolean] whether the model declared +followability+
      def followability?
        false
      end

      # Declares the model as followability-enabled.
      #
      #   class User < ApplicationRecord
      #     followability can_follow: %w[User Company], friendship: false
      #   end
      #
      # @param can_follow [Array<String, Class>, nil] the types this model may follow;
      #   defaults to the model itself
      # @param friendship [Boolean] accepting a request creates a mutual follow, and
      #   unfollowing removes both directions
      # @param counter_cache [Boolean] maintain +followers_count+ and +following_count+
      def followability(can_follow: nil, friendship: false, counter_cache: false)
        Model.setup(self, can_follow:, friendship:, counter_cache:)
      end
    end

    class << self
      # Applies the +followability+ declaration to +klass+.
      # @api private
      def setup(klass, **options)
        validate_declaration!(klass)

        klass.class_attribute :followability_config, instance_writer: false, instance_predicate: false
        klass.followability_config = Config.new(base_class: klass, **options)
        klass.define_singleton_method(:followability?) { true }

        Associations.define(klass)
        klass.include Readers, Predicates, Actions
        klass.extend Scopes
        return unless klass.followability_config.counter_cache?

        klass.include CounterCache
        klass.extend CounterCache::ClassMethods
      end

      # @return [Boolean] whether +object+ is a persisted followability-enabled record
      # @api private
      def record?(object)
        object.is_a?(ActiveRecord::Base) && object.class.followability? && object.persisted?
      end

      # @return [Boolean] whether two records are the same row (STI and cross-type safe)
      # @api private
      def same_record?(left, right)
        same_type?(left, right) && left.id == right.id
      end

      # @api private
      def same_type?(left, right)
        left.class.polymorphic_name == right.class.polymorphic_name
      end

      # @api private
      def exists?(actor, target, kind, status = nil)
        return false unless record?(actor) && record?(target)

        scope = Relationship.where(followerable: actor, followable: target, kind:)
        scope = scope.where(status:) if status
        scope.exists?
      end

      # Records of +type+ whose id appears on +side+ of the given relationships.
      # @api private
      def records(type, relationships, side)
        ids = relationships.where("#{side}_type": type.polymorphic_name).select(:"#{side}_id")
        type.where(type.primary_key => ids)
      end

      # Turns a class, class name or symbol into a class.
      # @api private
      def resolve_type(type)
        case type
        when Class then type
        when String, Symbol then type.to_s.camelize.constantize
        else raise ArgumentError, "expected a model class or class name, got #{type.inspect}"
        end
      end

      private

      def validate_declaration!(klass)
        unless klass.base_class == klass
          raise ConfigurationError, "declare followability on #{klass.base_class.name}; STI subclasses inherit it"
        end
        raise ConfigurationError, "#{klass.name} already declares followability" if klass.followability?

        clashes = defined_names.select { |name| klass.method_defined?(name) || klass.private_method_defined?(name) }
        return if clashes.empty?

        raise ConfigurationError,
              "#{klass.name} already defines #{clashes.join(', ')}; followability would replace " \
              'them. Rename them or declare followability first.'
      end

      # Instance methods followability adds, which must not already exist on the model.
      # The approval hook is meant to be overridden, so it may already be defined.
      def defined_names
        @defined_names ||= (
          Associations.names + [Readers, Predicates, Actions].flat_map(&:public_instance_methods)
        ).uniq - [:follow_approval_required?]
      end
    end
  end
end
