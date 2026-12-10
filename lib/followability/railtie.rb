# frozen_string_literal: true

module Followability
  # Adds the gem's locales to the Rails I18n load path.
  class Railtie < Rails::Railtie
    initializer 'followability.i18n' do
      config.i18n.load_path |= Followability::LOCALE_PATHS
    end
  end
end
