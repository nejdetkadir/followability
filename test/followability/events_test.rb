# frozen_string_literal: true

require 'test_helper'

class EventsTest < Followability::TestCase
  def setup
    super
    @alice = user('alice')
    @bob = user('bob')
  end

  def test_each_action_publishes_its_event
    @bob.update!(private_account: true)

    events = capture_events do
      @alice.follow(@bob)
      @bob.accept_follow_request(@alice)
      @alice.unfollow(@bob)
      @alice.follow(@bob)
      @bob.decline_follow_request(@alice)
      @alice.follow(@bob)
      @alice.cancel_follow_request(@bob)
      @alice.follow(@bob)
      @alice.unfollow(@bob)
      @bob.follow(@alice)
      @alice.remove_follower(@bob)
      @alice.block(@bob)
      @alice.unblock(@bob)
      @alice.mute(@bob)
      @alice.unmute(@bob)
    end

    assert_equal %i[
      follow_requested follow_request_accepted unfollow
      follow_requested follow_request_declined
      follow_requested follow_request_cancelled
      follow_requested follow_request_cancelled
      follow follower_removed
      block unblock mute unmute
    ], events.map(&:first)
  end

  def test_payload
    events = capture_events { @alice.follow(@bob) }

    name, payload = events.sole

    assert_equal :follow, name
    assert_equal @alice, payload[:actor]
    assert_equal @bob, payload[:target]
    assert_equal Followability::Relationship.sole, payload[:relationship]
  end

  def test_failures_publish_nothing
    events = capture_events do
      @alice.follow(@alice)
      @alice.unfollow(@bob)
    end

    assert_empty events
  end

  def test_events_wait_for_the_outer_transaction_to_commit
    events = []
    subscriber = Followability.subscribe(:follow) { |event| events << event }

    User.transaction do
      @alice.follow(@bob)

      assert_empty events
    end

    assert_equal 1, events.size
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  def test_rolled_back_transactions_publish_nothing
    events = capture_events do
      User.transaction do
        @alice.follow(@bob)
        raise ActiveRecord::Rollback
      end
    end

    assert_empty events
    refute @alice.following?(@bob)
  end

  def test_subscribe_to_a_single_event
    names = []
    subscriber = Followability.subscribe(:block) { |event| names << event.name }

    @alice.follow(@bob)
    @alice.block(@bob)

    assert_equal ['block.followability'], names
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  def test_unknown_events_raise
    assert_raises(ArgumentError) { Followability.subscribe(:like) {} }
    assert_equal 'unfollow.followability', Followability.event_name(:unfollow)
  end
end
