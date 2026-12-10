# frozen_string_literal: true

require_relative '../migration_helpers'

module Followability
  module Generators
    # rails g followability:upgrade
    class UpgradeGenerator < Rails::Generators::Base
      include MigrationHelpers

      source_root File.expand_path('templates', __dir__)

      desc 'Creates a migration that converts followability 1.x data to the 2.0 schema.'

      def create_migration_file
        migration_template 'upgrade_followability_to_v2.rb.tt',
                           File.join(db_migrate_path, 'upgrade_followability_to_v2.rb')
      end

      def old_locale_notice
        return unless File.exist?(File.join(destination_root, 'config/locales/followability.en.yml'))

        say_status :notice, 'config/locales/followability.en.yml uses 1.x keys; delete it or ' \
                            'regenerate it with `rails g followability:install --locales`', :yellow
      end
    end
  end
end
