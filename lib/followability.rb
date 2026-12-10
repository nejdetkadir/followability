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
end

I18n.load_path |= Followability::LOCALE_PATHS

require_relative 'followability/railtie' if defined?(Rails::Railtie)

ActiveSupport.on_load(:active_record) do
  extend Followability::Model::Macro
end
