# frozen_string_literal: true

require 'active_support'
require 'active_record'

require_relative 'followability/version'

module Followability
  require_relative 'followability/followable/associations'
  require_relative 'followability/followable/callbacks'
  require_relative 'followability/followable/actions/common'
  require_relative 'followability/followable/actions/follow'
  require_relative 'followability/followable/actions/block'
  require_relative 'followability/followable'
  require_relative 'followability/relationship'

  LOCALE_PATHS = Dir[File.expand_path('../config/locales/*.yml', __dir__)].freeze
end

I18n.load_path |= Followability::LOCALE_PATHS

require_relative 'followability/railtie' if defined?(Rails::Railtie)

ActiveSupport.on_load(:active_record) do
  extend Followability::Followable
end
