# frozen_string_literal: true

require 'active_support'
require 'active_record'

require_relative 'followability/version'
require_relative 'followability/errors'
require_relative 'followability/result'
require_relative 'followability/events'
require_relative 'followability/model'

# Followability adds follow, follow request, block and mute relationships to
# Active Record models. See docs/ for guides and the README for an overview.
module Followability
  autoload :Relationship, 'followability/relationship'

  # The locale files shipped with the gem (English and Turkish).
  LOCALE_PATHS = Dir[File.expand_path('../config/locales/*.yml', __dir__)].freeze

  class << self
    # The class {Relationship} inherits from, as a String. Defaults to
    # "ActiveRecord::Base". Set it to "ApplicationRecord" (or another abstract class)
    # in an initializer when your models use a non-default database connection.
    #
    #   Followability.parent_class = "ApplicationRecord"
    #
    # @raise [ConfigurationError] if {Relationship} is already loaded
    def parent_class=(name)
      unless autoload?(:Relationship)
        raise ConfigurationError, 'set Followability.parent_class before Followability::Relationship is loaded'
      end

      @parent_class = name.to_s
    end

    # @return [String] the configured parent class name
    def parent_class
      @parent_class || 'ActiveRecord::Base'
    end
  end
end

I18n.load_path |= Followability::LOCALE_PATHS

require_relative 'followability/railtie' if defined?(Rails::Railtie)

ActiveSupport.on_load(:active_record) do
  extend Followability::Model::Macro
end
