# frozen_string_literal: true

require_relative '../migration_helpers'

module Followability
  module Generators
    # rails g followability:counter_cache User
    class CounterCacheGenerator < Rails::Generators::NamedBase
      include MigrationHelpers

      source_root File.expand_path('templates', __dir__)

      desc 'Adds followers_count and following_count to a model and backfills them.'

      # Writes db/migrate/<timestamp>_add_followability_counters_to_<table>.rb.
      def create_migration_file
        migration_template 'add_followability_counters.rb.tt',
                           File.join(db_migrate_path, "add_followability_counters_to_#{table_name}.rb")
      end

      # Reminds to enable counter_cache on the model.
      def next_steps
        say_status :next, "add `counter_cache: true` to the followability declaration in #{class_name}", :green
      end
    end
  end
end
