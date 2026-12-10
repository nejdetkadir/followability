# frozen_string_literal: true

module Followability
  module Model
    # Runs one action: checks the target, wraps the writes in a transaction,
    # turns unique-index races into results and publishes the event.
    # @api private
    class Operation
      ALREADY_EXISTS = {
        block: :already_blocking,
        mute: :already_muting
      }.freeze

      attr_reader :action, :actor, :target

      def initialize(action, actor, target)
        @action = action
        @actor = actor
        @target = target
      end

      def call(check_followable:, &)
        if (code = precondition_error(check_followable))
          return failure(code)
        end

        perform(&).publish
      end

      def success(status, relationship, event:)
        Result.success(action:, status:, actor:, target:, relationship:, event:)
      end

      def failure(error, relationship = nil)
        Result.failure(action:, error:, actor:, target:, relationship:)
      end

      # Finds the row and attaches the records we already hold, so callbacks
      # (counter caches) can update them in memory without extra queries.
      def relationship(from, to, kind)
        Relationship.find_by(followerable: from, followable: to, kind:)&.tap do |row|
          row.association(:followerable).target = from
          row.association(:followable).target = to
        end
      end

      def create!(from, to, kind, status = :accepted)
        Relationship.create!(followerable: from, followable: to, kind:, status:)
      end

      # Ensures an accepted follow from +from+ to +to+ (used by friendship mode).
      def accept_follow!(from, to)
        existing = relationship(from, to, :follow)
        return create!(from, to, :follow) unless existing

        existing.update!(status: :accepted) unless existing.accepted?
        existing
      end

      def destroy_follow(from, to)
        relationship(from, to, :follow)&.destroy!
      end

      def friendship?
        actor.followability_config.friendship? && Model.same_type?(actor, target)
      end

      private

      # Runs the action in a transaction on every connection pool involved, after
      # locking both participants, so concurrent actions on the same pair run one
      # after the other. Lost unique-index races become results.
      def perform
        within_transactions(transaction_classes) do
          lock_participants!
          yield self
        end
      rescue ActiveRecord::RecordNotUnique
        failure(already_exists_error)
      rescue ActiveRecord::RecordInvalid => e
        failure(:record_invalid, e.record)
      end

      # Relationship first, then the participants' classes when they use other pools.
      def transaction_classes
        [Relationship, actor.class, target.class].uniq(&:connection_pool)
      end

      def within_transactions(classes, &block)
        return yield if classes.empty?

        classes.first.transaction(requires_new: true) { within_transactions(classes.drop(1), &block) }
      end

      # SELECT ... FOR UPDATE on both records, always in the same order to avoid
      # deadlocks. SQLite ignores row locks; its transactions are already serialized.
      def lock_participants!
        [actor, target].sort_by { |record| [record.class.polymorphic_name, record.id.to_s] }.each do |record|
          klass = record.class.base_class
          klass.unscoped.where(klass.primary_key => record.id).lock.pluck(klass.primary_key)
        end
      end

      def precondition_error(check_followable)
        return :record_invalid unless actor.persisted?
        return :invalid_target unless Model.record?(target)
        return :self if Model.same_record?(actor, target)

        :not_followable if check_followable && !actor.followability_config.can_follow?(target.class)
      end

      def already_exists_error
        ALREADY_EXISTS.fetch(action) do
          relationship(actor, target, :follow)&.requested? ? :already_requested : :already_following
        end
      end
    end
  end
end
