# frozen_string_literal: true

require_relative 'lib/followability/version'

Gem::Specification.new do |spec|
  spec.name = 'followability'
  spec.version = Followability::VERSION
  spec.authors = ['nejdetkadir']
  spec.email = ['nejdetkadir.550@gmail.com']

  spec.summary = 'Follows, follow requests, blocks and mutes for Active Record models.'
  spec.description = 'Adds follows, optional follow requests, blocks, mutes, friendship mode, ' \
                     'counter caches and ActiveSupport::Notifications events to Active Record models.'
  spec.homepage = "https://github.com/nejdetkadir/#{spec.name}"
  spec.license = 'MIT'
  spec.required_ruby_version = '>= 3.2'

  spec.metadata['source_code_uri'] = spec.homepage
  spec.metadata['changelog_uri'] = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata['documentation_uri'] = "#{spec.homepage}/blob/main/docs/api.md"
  spec.metadata['bug_tracker_uri'] = "#{spec.homepage}/issues"

  spec.files = Dir['lib/**/*', 'config/**/*', 'sig/**/*'] +
               %w[README.md CHANGELOG.md LICENSE llms.txt llms-full.txt]
  spec.bindir = 'exe'
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ['lib']

  spec.metadata['rubygems_mfa_required'] = 'true'

  spec.add_dependency 'activerecord', '>= 7.2'
  spec.add_dependency 'activesupport', '>= 7.2'
end
