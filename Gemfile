# frozen_string_literal: true

source 'https://rubygems.org'

# Specify your gem's dependencies in followability.gemspec
gemspec

gem 'minitest', '~> 5.0'
gem 'railties', ENV.fetch('RAILS_VERSION', '>= 7.2')
gem 'rake', '~> 13.0'
gem 'rubocop', '~> 1.21'

if ENV['RAILS_VERSION']
  gem 'activerecord', ENV['RAILS_VERSION']
  gem 'activesupport', ENV['RAILS_VERSION']
end

case ENV.fetch('DB', 'sqlite3')
when 'postgresql' then gem 'pg', '>= 1.1'
else gem 'sqlite3', '>= 2.0'
end
