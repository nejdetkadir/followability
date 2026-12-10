# frozen_string_literal: true

module Followability
  # One row per (actor, target, kind). The unique index on those columns
  # guarantees at most one follow, one block and one mute per ordered pair.
  #
  # +followerable+ is the actor and +followable+ the target; {#actor} and
  # {#target} are readable aliases.
  class Relationship < ActiveRecord::Base
    self.table_name = 'followability_relationships'

    enum :kind, { follow: 0, block: 1, mute: 2 }, validate: true
    enum :status, { requested: 0, accepted: 1 }, validate: true

    belongs_to :followerable, polymorphic: true
    belongs_to :followable, polymorphic: true

    validate :blocks_and_mutes_are_accepted
    validate :actor_is_not_target

    alias_attribute :actor_id, :followerable_id
    alias_attribute :target_id, :followable_id

    # @return [ActiveRecord::Base] the record that follows, blocks or mutes
    def actor
      followerable
    end

    # @return [ActiveRecord::Base] the record that is followed, blocked or muted
    def target
      followable
    end

    private

    def blocks_and_mutes_are_accepted
      errors.add(:status, :inclusion) if !follow? && requested?
    end

    def actor_is_not_target
      return unless followerable_type == followable_type && followerable_id == followable_id

      errors.add(:followable, :invalid)
    end
  end
end
