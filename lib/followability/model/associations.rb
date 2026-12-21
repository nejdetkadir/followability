# frozen_string_literal: true

module Followability
  module Model
    # Defines the associations of a followability model.
    # @api private
    module Associations
      RELATIONSHIP = 'Followability::Relationship'

      # Writing through these associations would skip the rules (blocks, approval),
      # counter caches and events, so the collection writers raise instead.
      module ReadOnly
        WRITERS = %i[<< push append concat build new create create! delete destroy
                     delete_all destroy_all clear replace insert insert! upsert].freeze

        WRITERS.each do |writer|
          define_method(writer) do |*, **, &|
            raise Followability::Error,
                  "#{proxy_association.reflection.name} is read-only; use follow, unfollow, block, mute " \
                  'and the other followability actions instead'
          end
        end
      end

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
        read_only = { extend: ReadOnly }
        klass.has_many :outgoing_followability_relationships,
                       as: :followerable, class_name: RELATIONSHIP, dependent: :destroy, **read_only
        klass.has_many :incoming_followability_relationships,
                       as: :followable, class_name: RELATIONSHIP, dependent: :destroy, **read_only

        SCOPED.each do |name, (scope, side)|
          klass.has_many name, scope, as: side, class_name: RELATIONSHIP, **read_only
        end

        THROUGH.each do |name, (through, source)|
          klass.has_many name, through:, source:, source_type: klass.polymorphic_name, class_name: klass.name,
                               **read_only
        end
      end

      # Every association name, including the generated writers.
      def self.names
        [:outgoing_followability_relationships, :incoming_followability_relationships, *SCOPED.keys, *THROUGH.keys]
      end
    end
  end
end
