# frozen_string_literal: true

module Followability
  module Model
    # Defines the associations of a followability model.
    # @api private
    module Associations
      RELATIONSHIP = 'Followability::Relationship'

      # name => [scope, polymorphic side of self]
      SCOPED = {
        followability_outgoing_follows: [-> { follow.accepted }, :followerable],
        followability_incoming_follows: [-> { follow.accepted }, :followable],
        followability_outgoing_requests: [-> { follow.requested }, :followerable],
        followability_incoming_requests: [-> { follow.requested }, :followable],
        followability_outgoing_blocks: [-> { block }, :followerable],
        followability_incoming_blocks: [-> { block }, :followable],
        followability_outgoing_mutes: [-> { mute }, :followerable]
      }.freeze

      # reader => [through, source]
      THROUGH = {
        following: %i[followability_outgoing_follows followable],
        followers: %i[followability_incoming_follows followerable],
        outgoing_follow_requests: %i[followability_outgoing_requests followable],
        incoming_follow_requests: %i[followability_incoming_requests followerable],
        blocking: %i[followability_outgoing_blocks followable],
        blockers: %i[followability_incoming_blocks followerable],
        muting: %i[followability_outgoing_mutes followable]
      }.freeze

      def self.define(klass)
        klass.has_many :outgoing_followability_relationships,
                       as: :followerable, class_name: RELATIONSHIP, dependent: :destroy
        klass.has_many :incoming_followability_relationships,
                       as: :followable, class_name: RELATIONSHIP, dependent: :destroy

        SCOPED.each do |name, (scope, side)|
          klass.has_many name, scope, as: side, class_name: RELATIONSHIP
        end

        THROUGH.each do |name, (through, source)|
          klass.has_many name, through:, source:, source_type: klass.polymorphic_name, class_name: klass.name
        end
      end
    end
  end
end
