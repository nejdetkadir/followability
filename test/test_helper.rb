# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path('../lib', __dir__)
require 'followability'

require 'minitest/autorun'
require_relative 'support/database'
require_relative 'support/schema'
require_relative 'support/models'

module Followability
  class TestCase < Minitest::Test
    def setup
      super
      I18n.locale = :en
      [Followability::Relationship, User, Company, Member, Page, Post].each(&:delete_all)
    end

    # Collects the followability events published while the block runs.
    def capture_events(&)
      events = []
      subscriber = Followability.subscribe do |event|
        events << [event.name.delete_suffix('.followability').to_sym, event.payload]
      end
      yield
      events
    ensure
      ActiveSupport::Notifications.unsubscribe(subscriber)
    end

    def user(name = 'user', **attributes)
      User.create!(name:, **attributes)
    end

    def assert_success(result, status)
      assert_predicate result, :success?, "expected success, got #{result.inspect}"
      assert_equal status, result.status
    end

    def assert_failure(result, error)
      assert_predicate result, :failure?, "expected failure, got #{result.inspect}"
      assert_equal error, result.error
    end
  end
end
