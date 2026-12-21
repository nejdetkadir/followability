# frozen_string_literal: true

require 'test_helper'

class BlockAndMuteTest < Followability::TestCase
  def setup
    super
    @alice = user('alice')
    @bob = user('bob')
  end

  def test_block_removes_follows_in_both_directions
    @alice.follow(@bob)
    @bob.follow(@alice)

    result = @alice.block(@bob)

    assert_success result, :blocked
    assert @alice.blocking?(@bob)
    assert @bob.blocked_by?(@alice)
    refute @alice.following?(@bob)
    refute @bob.following?(@alice)
  end

  def test_block_removes_pending_requests
    @alice.update!(private_account: true)
    @bob.follow(@alice)

    @alice.block(@bob)

    refute @bob.follow_requested?(@alice)
  end

  def test_blocks_prevent_follows_in_both_directions
    @alice.block(@bob)

    assert_failure @bob.follow(@alice), :blocked_by
    assert_failure @alice.follow(@bob), :blocked
  end

  def test_block_twice_and_mutual_blocks
    @alice.block(@bob)

    assert_failure @alice.block(@bob), :already_blocking
    assert_success @bob.block(@alice), :blocked
  end

  def test_unblock
    @alice.block(@bob)

    assert_success @alice.unblock(@bob), :unblocked
    refute @alice.blocking?(@bob)
    assert_failure @alice.unblock(@bob), :not_blocking
    assert_success @bob.follow(@alice), :following
  end

  def test_block_associations
    carol = user('carol')
    @alice.block(@bob)
    carol.block(@alice)

    assert_equal [@bob], @alice.blocking.to_a
    assert_equal [carol], @alice.blockers.to_a
  end

  def test_mute_keeps_follows
    @alice.follow(@bob)

    assert_success @alice.mute(@bob), :muted
    assert @alice.muting?(@bob)
    assert @bob.muted_by?(@alice)
    assert @alice.following?(@bob)
    assert_equal [@bob], @alice.muting.to_a
  end

  def test_mute_twice_and_unmute
    @alice.mute(@bob)

    assert_failure @alice.mute(@bob), :already_muting
    assert_success @alice.unmute(@bob), :unmuted
    assert_failure @alice.unmute(@bob), :not_muting
  end

  def test_block_and_mute_validate_the_target
    assert_failure @alice.block(@alice), :self
    assert_failure @alice.block(nil), :invalid_target
    assert_failure @alice.mute(Post.create!), :invalid_target
  end

  def test_lost_race_on_mute
    @alice.mute(@bob)
    @alice.define_singleton_method(:muting?) { |_record| false }

    assert_failure @alice.mute(@bob), :already_muting
  end

  def test_lost_race_inside_an_outer_transaction_keeps_the_transaction_usable
    @alice.block(@bob)
    @alice.define_singleton_method(:blocking?) { |_record| false }

    User.transaction do
      assert_failure @alice.block(@bob), :already_blocking
      assert_success @alice.mute(@bob), :muted
    end

    assert @alice.muting?(@bob)
  end
end
