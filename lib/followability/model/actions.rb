# frozen_string_literal: true

module Followability
  module Model
    # Actions return a {Followability::Result}; the bang variants raise a
    # {Followability::ActionError} subclass when the action fails.
    module Actions # rubocop:disable Metrics/ModuleLength
      ACTIONS = %i[
        follow unfollow
        accept_follow_request decline_follow_request cancel_follow_request remove_follower
        block unblock mute unmute
      ].freeze

      # Override on the target model to turn follows into requests,
      # for example for private accounts.
      #
      # @param _follower [ActiveRecord::Base] the record that wants to follow
      # @return [Boolean]
      def follow_approval_required?(_follower)
        false
      end

      # Follows +target+, or sends a request when the target requires approval.
      # Success status: +:following+ or +:requested+.
      def follow(target)
        followability_operation(:follow, target, check_followable: true) do |op|
          next op.failure(:blocked) if blocking?(target)
          next op.failure(:blocked_by) if blocked_by?(target)

          if (existing = op.relationship(self, target, :follow))
            next op.failure(existing.accepted? ? :already_following : :already_requested)
          end

          if target.follow_approval_required?(self)
            op.success(:requested, op.create!(self, target, :follow, :requested), event: :follow_requested)
          else
            relationship = op.create!(self, target, :follow)
            op.accept_follow!(target, self) if op.friendship?
            op.success(:following, relationship, event: :follow)
          end
        end
      end

      # Removes this record's follow or pending request. In friendship mode the
      # reverse follow is removed too. Success status: +:unfollowed+.
      def unfollow(target)
        followability_operation(:unfollow, target) do |op|
          relationship = op.relationship(self, target, :follow)
          next op.failure(:not_following) unless relationship

          relationship.destroy!
          op.destroy_follow(target, self) if op.friendship?
          event = relationship.requested? ? :follow_request_cancelled : :unfollow
          op.success(:unfollowed, relationship, event:)
        end
      end

      # Accepts +follower+'s pending request. Success status: +:accepted+.
      def accept_follow_request(follower)
        followability_operation(:accept_follow_request, follower) do |op|
          relationship = op.relationship(follower, self, :follow)
          next op.failure(:no_request) unless relationship&.requested?

          relationship.update!(status: :accepted)
          op.accept_follow!(self, follower) if op.friendship?
          op.success(:accepted, relationship, event: :follow_request_accepted)
        end
      end

      # Deletes +follower+'s pending request. Success status: +:declined+.
      def decline_follow_request(follower)
        followability_operation(:decline_follow_request, follower) do |op|
          relationship = op.relationship(follower, self, :follow)
          next op.failure(:no_request) unless relationship&.requested?

          relationship.destroy!
          op.success(:declined, relationship, event: :follow_request_declined)
        end
      end

      # Deletes this record's pending request to +target+. Success status: +:cancelled+.
      def cancel_follow_request(target)
        followability_operation(:cancel_follow_request, target) do |op|
          relationship = op.relationship(self, target, :follow)
          next op.failure(:no_request) unless relationship&.requested?

          relationship.destroy!
          op.success(:cancelled, relationship, event: :follow_request_cancelled)
        end
      end

      # Removes +follower+'s accepted follow on this record. In friendship mode
      # this record's follow on +follower+ is removed too. Success status: +:removed+.
      def remove_follower(follower)
        followability_operation(:remove_follower, follower) do |op|
          relationship = op.relationship(follower, self, :follow)
          next op.failure(:not_follower) unless relationship&.accepted?

          relationship.destroy!
          op.destroy_follow(self, follower) if op.friendship?
          op.success(:removed, relationship, event: :follower_removed)
        end
      end

      # Blocks +target+ and removes follows and requests in both directions.
      # Success status: +:blocked+.
      def block(target)
        followability_operation(:block, target) do |op|
          next op.failure(:already_blocking) if blocking?(target)

          op.destroy_follow(self, target)
          op.destroy_follow(target, self)
          op.success(:blocked, op.create!(self, target, :block), event: :block)
        end
      end

      # Removes this record's block on +target+. Success status: +:unblocked+.
      def unblock(target)
        followability_operation(:unblock, target) do |op|
          relationship = op.relationship(self, target, :block)
          next op.failure(:not_blocking) unless relationship

          relationship.destroy!
          op.success(:unblocked, relationship, event: :unblock)
        end
      end

      # Mutes +target+. Muting does not change follows. Success status: +:muted+.
      def mute(target)
        followability_operation(:mute, target) do |op|
          next op.failure(:already_muting) if muting?(target)

          op.success(:muted, op.create!(self, target, :mute), event: :mute)
        end
      end

      # Removes this record's mute on +target+. Success status: +:unmuted+.
      def unmute(target)
        followability_operation(:unmute, target) do |op|
          relationship = op.relationship(self, target, :mute)
          next op.failure(:not_muting) unless relationship

          relationship.destroy!
          op.success(:unmuted, relationship, event: :unmute)
        end
      end

      ACTIONS.each do |action|
        define_method(:"#{action}!") do |target|
          result = Actions.instance_method(action).bind_call(self, target)
          raise result.to_error if result.failure?

          result
        end
      end

      private

      def followability_operation(action, target, check_followable: false, &)
        Operation.new(action, self, target).call(check_followable:, &)
      end
    end
  end
end
