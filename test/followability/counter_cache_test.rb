# frozen_string_literal: true

require 'test_helper'

class CounterCacheTest < Followability::TestCase
  def setup
    super
    @alice = user('alice')
    @bob = user('bob')
  end

  def test_follow_and_unfollow
    @alice.follow(@bob)

    assert_counts @alice, followers: 0, following: 1
    assert_counts @bob, followers: 1, following: 0

    @alice.unfollow(@bob)

    assert_counts @alice, followers: 0, following: 0
    assert_counts @bob, followers: 0, following: 0
  end

  def test_in_memory_records_are_updated_without_becoming_dirty
    @alice.follow(@bob)

    assert_equal 1, @alice.following_count
    refute_predicate @alice, :changed?
  end

  def test_in_memory_records_stay_in_sync_for_every_action
    @bob.update!(private_account: true)

    @alice.follow(@bob)
    @bob.accept_follow_request(@alice)

    assert_equal [1, 1], [@alice.following_count, @bob.followers_count]

    @alice.unfollow(@bob)

    assert_equal [0, 0], [@alice.following_count, @bob.followers_count]

    @bob.update!(private_account: false)
    @alice.follow(@bob)
    @bob.block(@alice)

    assert_equal [0, 0], [@alice.following_count, @bob.followers_count]
    refute_predicate @alice, :changed?
    refute_predicate @bob, :changed?
  end

  def test_requests_count_only_once_accepted
    @bob.update!(private_account: true)
    @alice.follow(@bob)

    assert_counts @bob, followers: 0, following: 0

    @bob.accept_follow_request(@alice)

    assert_counts @bob, followers: 1, following: 0
    assert_counts @alice, followers: 0, following: 1
  end

  def test_declined_and_cancelled_requests_do_not_change_counts
    @bob.update!(private_account: true)
    @alice.follow(@bob)
    @bob.decline_follow_request(@alice)
    @alice.follow(@bob)
    @alice.cancel_follow_request(@bob)

    assert_counts @bob, followers: 0, following: 0
    assert_counts @alice, followers: 0, following: 0
  end

  def test_block_and_remove_follower
    carol = user('carol')
    @alice.follow(@bob)
    @bob.follow(@alice)
    carol.follow(@bob)

    @bob.block(@alice)
    @bob.remove_follower(carol)

    assert_counts @alice, followers: 0, following: 0
    assert_counts @bob, followers: 0, following: 0
    assert_counts carol, followers: 0, following: 0
  end

  def test_destroying_a_record_decrements_the_other_side
    @alice.follow(@bob)

    @alice.destroy!

    assert_counts @bob, followers: 0, following: 0
  end

  def test_cross_type_follows_count_on_the_counter_cache_side_only
    acme = Company.create!(name: 'acme')

    @alice.follow(acme)

    assert_counts @alice, followers: 0, following: 1
  end

  def test_sti_records_share_the_base_class_counters
    admin = Admin.create!(name: 'root')

    admin.follow(@bob)

    assert_counts admin, followers: 0, following: 1
    assert_counts @bob, followers: 1, following: 0
  end

  def test_friendship_counts_both_directions
    ann = Member.create!(name: 'ann')
    ben = Member.create!(name: 'ben')

    ann.follow(ben)

    assert_counts ann, followers: 1, following: 1
    assert_counts ben, followers: 1, following: 1
  end

  def test_reset_followability_counters
    @alice.follow(@bob)
    User.update_all(followers_count: 42, following_count: 42)

    assert_equal 2, User.reset_followability_counters
    assert_counts @alice, followers: 0, following: 1
    assert_counts @bob, followers: 1, following: 0
  end

  def test_reset_followability_counters_on_a_scope_and_a_record
    @alice.follow(@bob)
    User.update_all(followers_count: 42, following_count: 42)

    User.where(id: @bob.id).reset_followability_counters

    assert_equal 42, @alice.reload.following_count
    assert_equal 1, @alice.reset_followability_counters!.following_count
  end

  def test_missing_columns_raise_a_helpful_error
    page = Page.create!(name: 'home')
    other = Page.create!(name: 'about')

    error = assert_raises(Followability::ConfigurationError) { page.follow(other) }
    assert_match(/rails g followability:counter_cache Page/, error.message)
    assert_equal 0, Followability::Relationship.count
  end

  def test_models_without_counter_cache_have_no_reset_methods
    refute_respond_to Company, :reset_followability_counters
  end

  private

  def assert_counts(record, followers:, following:)
    record.reload

    assert_equal followers, record.followers_count, "#{record.name} followers_count"
    assert_equal following, record.following_count, "#{record.name} following_count"
  end
end
