# frozen_string_literal: true

require_relative '../migration_helpers'

module Followability
  module Generators
    # rails g followability:install
    class InstallGenerator < Rails::Generators::Base
      include MigrationHelpers

      source_root File.expand_path('templates', __dir__)

      class_option :locales, type: :boolean, default: false,
                             desc: 'Copy the locale files into config/locales to customize them'

      desc 'Creates the followability_relationships migration.'

      # Writes db/migrate/<timestamp>_create_followability_relationships.rb.
      def create_migration_file
        migration_template 'create_followability_relationships.rb.tt',
                           File.join(db_migrate_path, 'create_followability_relationships.rb')
      end

      # Copies the locale files when --locales is given.
      def copy_locales
        return unless options[:locales]

        Followability::LOCALE_PATHS.each do |path|
          copy_file path, "config/locales/followability.#{File.basename(path)}"
        end
      end
    end
  end
end
