# frozen_string_literal: true

require 'test_helper'

class FollowTest < Followability::TestCase
  def setup
    super
    @alice = user('alice')
    @bob = user('bob')
  end

  def test_follow_is_direct_by_default
    result = @alice.follow(@bob)

    assert_success result, :following
    assert_predicate result.relationship, :accepted?
    assert @alice.following?(@bob)
    assert @bob.followed_by?(@alice)
    assert_equal [@alice], @bob.followers.to_a
    assert_equal [@bob], @alice.following.to_a
  end

  def test_follow_sends_a_request_when_the_target_requires_approval
    @bob.update!(private_account: true)

    result = @alice.follow(@bob)

    assert_success result, :requested
    assert @alice.follow_requested?(@bob)
    assert @bob.follow_request_from?(@alice)
    refute @alice.following?(@bob)
    assert_equal [@alice], @bob.incoming_follow_requests.to_a
    assert_equal [@bob], @alice.outgoing_follow_requests.to_a
  end

  def test_follow_twice
    @alice.follow(@bob)

    assert_failure @alice.follow(@bob), :already_following
  end

  def test_request_twice
    @bob.update!(private_account: true)
    @alice.follow(@bob)

    assert_failure @alice.follow(@bob), :already_requested
  end

  def test_invalid_targets
    assert_failure @alice.follow(@alice), :self
    assert_failure @alice.follow(nil), :invalid_target
    assert_failure @alice.follow(Post.create!), :invalid_target
    assert_failure @alice.follow(User.new), :invalid_target
    assert_failure @alice.follow('bob'), :invalid_target
  end

  def test_unsaved_actor
    assert_failure User.new.follow(@bob), :record_invalid
  end

  def test_unfollow
    @alice.follow(@bob)

    assert_success @alice.unfollow(@bob), :unfollowed
    refute @alice.following?(@bob)
    assert_failure @alice.unfollow(@bob), :not_following
  end

  def test_unfollow_withdraws_a_pending_request
    @bob.update!(private_account: true)
    @alice.follow(@bob)

    assert_success @alice.unfollow(@bob), :unfollowed
    refute @alice.follow_requested?(@bob)
  end

  def test_unfollow_does_not_touch_blocks_or_mutes
    @alice.follow(@bob)
    @alice.mute(@bob)

    @alice.unfollow(@bob)

    assert @alice.muting?(@bob)
  end

  def test_accept_follow_request
    @bob.update!(private_account: true)
    @alice.follow(@bob)

    result = @bob.accept_follow_request(@alice)

    assert_success result, :accepted
    assert @alice.following?(@bob)
    assert_empty @bob.incoming_follow_requests
    assert_failure @bob.accept_follow_request(@alice), :no_request
  end

  def test_accept_without_request
    assert_failure @bob.accept_follow_request(@alice), :no_request
  end

  def test_decline_follow_request
    @bob.update!(private_account: true)
    @alice.follow(@bob)

    assert_success @bob.decline_follow_request(@alice), :declined
    refute @alice.follow_requested?(@bob)
    assert_failure @bob.decline_follow_request(@alice), :no_request
  end

  def test_cancel_follow_request
    @bob.update!(private_account: true)
    @alice.follow(@bob)

    assert_success @alice.cancel_follow_request(@bob), :cancelled
    refute @alice.follow_requested?(@bob)
    assert_failure @alice.cancel_follow_request(@bob), :no_request
  end

  def test_cancel_does_not_remove_an_accepted_follow
    @alice.follow(@bob)

    assert_failure @alice.cancel_follow_request(@bob), :no_request
    assert @alice.following?(@bob)
  end

  def test_remove_follower
    @alice.follow(@bob)

    assert_success @bob.remove_follower(@alice), :removed
    refute @alice.following?(@bob)
    assert_failure @bob.remove_follower(@alice), :not_follower
  end

  def test_remove_follower_ignores_pending_requests
    @bob.update!(private_account: true)
    @alice.follow(@bob)

    assert_failure @bob.remove_follower(@alice), :not_follower
    assert @alice.follow_requested?(@bob)
  end

  def test_relationship_rows_expose_timestamps
    @alice.follow(@bob)

    relationship = @bob.incoming_followability_relationships.sole

    assert_equal @alice, relationship.actor
    assert_equal @bob, relationship.target
    refute_nil relationship.created_at
  end

  def test_destroying_a_record_removes_its_relationships
    @alice.follow(@bob)
    @bob.follow(@alice)

    @alice.destroy!

    assert_equal 0, Followability::Relationship.count
  end

  def test_lost_race_on_the_unique_index_becomes_a_result
    @alice.follow(@bob)

    Thread.current[:followability_race] = true
    begin
      result = @alice.follow(@bob)
    ensure
      Thread.current[:followability_race] = nil
    end

    assert_failure result, :already_following
  end
end
