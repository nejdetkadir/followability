# frozen_string_literal: true

require 'rails/generators'
require 'rails/generators/active_record/migration'

module Followability
  # Rails generators: install, upgrade and counter_cache.
  module Generators
    # Shared helpers for followability's migration generators.
    module MigrationHelpers
      extend ActiveSupport::Concern
      include ActiveRecord::Generators::Migration

      included do
        class_option :primary_key_type, type: :string,
                                        desc: 'Primary key type of the referenced tables (for example uuid). ' \
                                              'Defaults to config.generators primary_key_type.'
      end

      private

      def migration_version
        "[#{ActiveRecord::Migration.current_version}]"
      end

      def key_type
        options[:primary_key_type] || configured_primary_key_type
      end

      def primary_key_type
        ", id: :#{key_type}" if key_type
      end

      def foreign_key_type
        ", type: :#{key_type}" if key_type
      end

      def configured_primary_key_type
        return unless defined?(Rails.application) && Rails.application

        Rails.application.config.generators.options.dig(:active_record, :primary_key_type)
      end
    end
  end
end
