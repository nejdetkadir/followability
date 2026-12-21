# frozen_string_literal: true

module Followability
  module Model
    # Chainable class-level scopes, for feeds and suggestions.
    module Scopes
      # Records +actor+ follows (accepted).
      def followed_by(actor)
        return none unless Model.record?(actor)

        followability_where_in(Relationship.follow.accepted.where(followerable: actor), :followable)
      end

      # Records that follow +target+ (accepted).
      def followers_of(target)
        return none unless Model.record?(target)

        followability_where_in(Relationship.follow.accepted.where(followable: target), :followerable)
      end

      # Excludes records +actor+ blocks.
      def not_blocked_by(actor)
        return all unless Model.record?(actor)

        followability_where_not_in(Relationship.block.where(followerable: actor), :followable)
      end

      # Excludes records that block +target+.
      def not_blocking(target)
        return all unless Model.record?(target)

        followability_where_not_in(Relationship.block.where(followable: target), :followerable)
      end

      # Excludes records +actor+ mutes.
      def not_muted_by(actor)
        return all unless Model.record?(actor)

        followability_where_not_in(Relationship.mute.where(followerable: actor), :followable)
      end

      private

      def followability_ids(relationships, side)
        relationships.where("#{side}_type": polymorphic_name).select(:"#{side}_id")
      end

      def followability_where_in(relationships, side)
        where(primary_key => followability_ids(relationships, side))
      end

      def followability_where_not_in(relationships, side)
        where.not(primary_key => followability_ids(relationships, side))
      end
    end
  end
end
