# frozen_string_literal: true

module Followability
  module Model
    # Maintains +followers_count+ and +following_count+ for models declared
    # with +counter_cache: true+. Counts include accepted follows of every type.
    module CounterCache
      # Counter column updated for each side of a follow.
      COLUMNS = { followable: 'followers_count', followerable: 'following_count' }.freeze

      class << self
        # Applies +delta+ to both sides of a follow relationship.
        # @api private
        def apply(relationship, delta)
          COLUMNS.each do |side, column|
            klass = relationship.class.polymorphic_class_for(relationship.public_send(:"#{side}_type"))
            next unless enabled?(klass)

            ensure_column!(klass, column)
            klass.update_counters(relationship.public_send(:"#{side}_id"), column => delta, touch: false)
            adjust_loaded_record(relationship, side, column, delta)
          end
        end

        # @api private
        def enabled?(klass)
          klass.respond_to?(:followability_config) && klass.followability_config.counter_cache?
        end

        private

        def ensure_column!(klass, column)
          return if klass.column_names.include?(column)

          raise ConfigurationError, "#{klass.name} uses counter_cache but has no #{column} column; " \
                                    "run `rails g followability:counter_cache #{klass.name}`"
        end

        # Keeps an in-memory actor or target in sync without marking it dirty.
        def adjust_loaded_record(relationship, side, column, delta)
          association = relationship.association(side)
          record = association.target if association.loaded?
          return unless record&.has_attribute?(column)

          record[column] = record[column].to_i + delta
          record.clear_attribute_changes([column])
        end
      end

      # Class methods for counter-cache models.
      module ClassMethods
        # Recomputes followers_count and following_count for every record in the
        # current scope, for example +User.reset_followability_counters+ or
        # +User.where(id: ids).reset_followability_counters+.
        #
        # @return [Integer] the number of updated rows
        def reset_followability_counters
          update_all(
            "followers_count = (#{followability_count_sql(:followable)}), " \
            "following_count = (#{followability_count_sql(:followerable)})"
          )
        end

        private

        def followability_count_sql(side)
          table = Relationship.arel_table
          Relationship.follow.accepted
                      .where(table[:"#{side}_type"].eq(polymorphic_name))
                      .where(table[:"#{side}_id"].eq(arel_table[primary_key]))
                      .select(Arel.star.count)
                      .to_sql
        end
      end

      # Recomputes this record's counters and reloads them.
      # @return [self]
      def reset_followability_counters!
        self.class.where(self.class.primary_key => id).reset_followability_counters
        reload
      end
    end
  end
end
