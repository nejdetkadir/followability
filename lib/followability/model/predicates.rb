# frozen_string_literal: true

module Followability
  module Model
    # Predicates return false for nil, unsaved or non-followability records.
    module Predicates
      def following?(record)
        Model.exists?(self, record, :follow, :accepted)
      end

      def followed_by?(record)
        Model.exists?(record, self, :follow, :accepted)
      end

      # Mutual accepted follows.
      def friends_with?(record)
        following?(record) && followed_by?(record)
      end

      # This record sent +record+ a pending follow request.
      def follow_requested?(record)
        Model.exists?(self, record, :follow, :requested)
      end

      # +record+ sent this record a pending follow request.
      def follow_request_from?(record)
        Model.exists?(record, self, :follow, :requested)
      end

      def blocking?(record)
        Model.exists?(self, record, :block)
      end

      def blocked_by?(record)
        Model.exists?(record, self, :block)
      end

      def muting?(record)
        Model.exists?(self, record, :mute)
      end

      def muted_by?(record)
        Model.exists?(record, self, :mute)
      end
    end
  end
end
