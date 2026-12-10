# frozen_string_literal: true

require 'bundler/gem_tasks'
require 'rake/testtask'

Rake::TestTask.new(:test) do |t|
  t.libs << 'test'
  t.libs << 'lib'
  t.test_files = FileList['test/**/*_test.rb']
end

require 'rubocop/rake_task'

RuboCop::RakeTask.new

require_relative 'tasks/llms'

namespace :docs do
  desc 'Regenerate llms-full.txt from README.md and docs/'
  task(:llms) { LlmsFull.write }
end

task default: %i[test rubocop]
