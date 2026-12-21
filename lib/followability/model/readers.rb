# frozen_string_literal: true

module Followability
  module Model
    # Readers that accept a type argument for cross-model relationships.
    # Without an argument they are the preloadable has_many associations.
    module Readers
      # @param type [Class, String, nil] another followability model; defaults to this one
      # @return [ActiveRecord::Relation] records with an accepted follow on this record
      def followers(type = nil)
        return super() if followability_default_type?(type)

        Model.records(Model.resolve_type(type), incoming_followability_relationships.follow.accepted, :followerable)
      end

      # @return [ActiveRecord::Relation] records this record follows (accepted)
      def following(type = nil)
        return super() if followability_default_type?(type)

        Model.records(Model.resolve_type(type), outgoing_followability_relationships.follow.accepted, :followable)
      end

      # @return [ActiveRecord::Relation] records that requested to follow this record
      def incoming_follow_requests(type = nil)
        return super() if followability_default_type?(type)

        Model.records(Model.resolve_type(type), incoming_followability_relationships.follow.requested, :followerable)
      end

      # @return [ActiveRecord::Relation] records this record requested to follow
      def outgoing_follow_requests(type = nil)
        return super() if followability_default_type?(type)

        Model.records(Model.resolve_type(type), outgoing_followability_relationships.follow.requested, :followable)
      end

      Associations.names.each do |name|
        ids = :"#{name.to_s.singularize}_ids="
        [:"#{name}=", ids].each do |writer|
          define_method(writer) do |*|
            raise Followability::Error, "#{name} is read-only; use the followability actions instead"
          end
        end
      end

      # @return [ActiveRecord::Relation] records with mutual accepted follows
      def friends
        followability_config.base_class.followed_by(self).followers_of(self)
      end

      private

      def followability_default_type?(type)
        type.nil? || Model.resolve_type(type) == followability_config.base_class
      end
    end
  end
end
