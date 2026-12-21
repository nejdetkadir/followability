# frozen_string_literal: true

require 'test_helper'

class FriendshipTest < Followability::TestCase
  def setup
    super
    @ann = Member.create!(name: 'ann')
    @ben = Member.create!(name: 'ben', closed: true)
  end

  def test_accepting_a_request_creates_a_mutual_follow
    assert_success @ann.follow(@ben), :requested

    @ben.accept_follow_request(@ann)

    assert @ann.friends_with?(@ben)
    assert_equal [@ben], @ann.friends.to_a
    assert_equal [@ann], @ben.friends.to_a
  end

  def test_accepting_upgrades_a_reverse_request
    @ann.update!(closed: true)
    @ann.follow(@ben)
    @ben.follow(@ann)

    @ben.accept_follow_request(@ann)

    assert @ann.friends_with?(@ben)
    assert_equal 2, Followability::Relationship.follow.accepted.count
  end

  def test_direct_follow_is_mutual_when_no_approval_is_needed
    @ben.update!(closed: false)

    assert_success @ann.follow(@ben), :following
    assert @ben.following?(@ann)
  end

  def test_unfollow_removes_both_directions
    @ann.follow(@ben)
    @ben.accept_follow_request(@ann)

    @ann.unfollow(@ben)

    refute @ann.following?(@ben)
    refute @ben.following?(@ann)
  end

  def test_remove_follower_removes_both_directions
    @ann.follow(@ben)
    @ben.accept_follow_request(@ann)

    @ben.remove_follower(@ann)

    assert_equal 0, Followability::Relationship.count
  end

  def test_block_ends_the_friendship
    @ann.follow(@ben)
    @ben.accept_follow_request(@ann)

    @ben.block(@ann)

    refute @ann.friends_with?(@ben)
    assert_equal 1, Followability::Relationship.count
  end
end
