# frozen_string_literal: true

require 'test_helper'

class HardeningTest < Followability::TestCase
  def setup
    super
    @alice = user('alice')
    @bob = user('bob')
  end

  def test_association_writers_are_read_only
    @bob.update!(private_account: true)

    assert_raises(Followability::Error) { @alice.following << @bob }
    assert_raises(Followability::Error) { @alice.blocking << @bob }
    assert_raises(Followability::Error) { @alice.following.create!(name: 'x') }
    assert_raises(Followability::Error) { @alice.following = [@bob] }
    assert_raises(Followability::Error) { @alice.following_ids = [@bob.id] }
    assert_raises(Followability::Error) { @alice.outgoing_followability_relationships.delete_all }

    @alice.follow(@bob)

    assert_raises(Followability::Error) { @bob.incoming_follow_requests.delete(@alice) }
    assert_raises(Followability::Error) { @bob.incoming_follow_requests.clear }
    assert @alice.follow_requested?(@bob)
    assert_equal 0, @alice.reload.following_count
  end

  def test_reading_and_preloading_still_work
    @alice.follow(@bob)

    assert_equal [@bob], @alice.following.where(name: 'bob').to_a
    assert_equal [@bob.id], @alice.following_ids
    assert_equal [@alice], User.includes(:followers).find(@bob.id).followers.to_a
  end

  def test_subscriber_errors_do_not_turn_a_committed_action_into_a_failure
    subscriber = Followability.subscribe(:follow) { raise ActiveRecord::RecordInvalid, Post.new }

    assert_raises(ActiveRecord::RecordInvalid) { @alice.follow(@bob) }
    assert @alice.following?(@bob)
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  def test_name_clashes_raise
    klass = Class.new(ActiveRecord::Base) do
      self.table_name = 'members'
      def self.name = 'ClashingMember'
      has_many :friends, class_name: 'Post'
      def block(_reason) = :custom
    end

    error = assert_raises(Followability::ConfigurationError) { klass.followability }
    assert_match(/already defines .*friends/, error.message)
    assert_match(/block/, error.message)
  end

  def test_the_approval_hook_may_be_defined_before_the_declaration
    klass = Class.new(ActiveRecord::Base) do
      self.table_name = 'members'
      def self.name = 'HookFirstMember'
      def follow_approval_required?(_follower) = true
      followability
    end

    assert_predicate klass, :followability?
  end

  def test_parent_class_is_configurable_before_loading
    script = <<~RUBY
      require 'active_record'
      require 'followability'
      class ApplicationRecord < ActiveRecord::Base
        self.abstract_class = true
      end
      Followability.parent_class = 'ApplicationRecord'
      print Followability::Relationship.superclass
    RUBY
    output = IO.popen([RbConfig.ruby, '-Ilib', '-e', script], err: File::NULL, &:read)

    assert_equal 'ApplicationRecord', output
  end

  def test_parent_class_cannot_change_after_loading
    Followability::Relationship.name

    assert_raises(Followability::ConfigurationError) { Followability.parent_class = 'ApplicationRecord' }
  end

  def test_actions_use_the_relationship_connection_transaction
    events = capture_events do
      Followability::Relationship.transaction do
        @alice.follow(@bob)
        raise ActiveRecord::Rollback
      end
    end

    assert_empty events
    refute @alice.following?(@bob)
  end
end
