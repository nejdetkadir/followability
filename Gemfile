# frozen_string_literal: true

source 'https://rubygems.org'

# Specify your gem's dependencies in followability.gemspec
gemspec

gem 'minitest', '~> 5.0'
gem 'railties', ENV.fetch('RAILS_VERSION', '>= 7.2')
gem 'rake', '~> 13.0'
gem 'rbs', require: false
gem 'rubocop', '~> 1.21'
gem 'yard', require: false

if ENV['RAILS_VERSION']
  gem 'activerecord', ENV['RAILS_VERSION']
  gem 'activesupport', ENV['RAILS_VERSION']
end

case ENV.fetch('DB', 'sqlite3')
when 'postgresql' then gem 'pg', '>= 1.1'
when 'sqlite3' then gem 'sqlite3', '>= 2.0'
when 'mysql' then gem 'trilogy', '>= 2.7'
end
