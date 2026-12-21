# frozen_string_literal: true

require 'test_helper'

class QueriesTest < Followability::TestCase
  def setup
    super
    @alice = user('alice')
    @bob = user('bob')
    @carol = user('carol')
  end

  def test_predicates_return_false_for_unsupported_arguments
    predicates = %i[following? followed_by? friends_with? follow_requested? follow_request_from?
                    blocking? blocked_by? muting? muted_by?]

    [nil, User.new, Post.create!, 'bob', 42].each do |argument|
      predicates.each do |predicate|
        refute @alice.public_send(predicate, argument), "#{predicate}(#{argument.inspect})"
      end
    end
  end

  def test_friends
    @alice.follow(@bob)
    @bob.follow(@alice)
    @alice.follow(@carol)

    assert @alice.friends_with?(@bob)
    refute @alice.friends_with?(@carol)
    assert_equal [@bob], @alice.friends.to_a
  end

  def test_followed_by_and_followers_of
    @alice.follow(@bob)
    @alice.follow(@carol)
    @carol.follow(@bob)

    assert_equal [@bob, @carol].sort_by(&:id), User.followed_by(@alice).order(:id).to_a
    assert_equal [@alice, @carol].sort_by(&:id), User.followers_of(@bob).order(:id).to_a
  end

  def test_scopes_chain_with_other_conditions
    @alice.follow(@bob)
    @alice.follow(@carol)

    assert_equal [@carol], User.followed_by(@alice).where(name: 'carol').to_a
    assert_equal [@carol], User.where(name: 'carol').followed_by(@alice).to_a
  end

  def test_feed_filters
    dave = user('dave')
    @alice.block(@bob)
    @carol.block(@alice)
    @alice.mute(dave)

    visible = User.where.not(id: @alice.id).not_blocked_by(@alice).not_blocking(@alice).not_muted_by(@alice)

    assert_empty visible.to_a
    assert_equal [@carol, dave].sort_by(&:id), User.where.not(id: @alice.id).not_blocked_by(@alice).order(:id).to_a
  end

  def test_scopes_with_nil
    assert_empty User.followed_by(nil)
    assert_empty User.followers_of(nil)
    assert_equal 3, User.not_blocked_by(nil).count
    assert_equal 3, User.not_blocking(nil).count
    assert_equal 3, User.not_muted_by(nil).count
  end

  def test_followers_can_be_preloaded
    @bob.follow(@alice)
    @carol.follow(@alice)

    users = User.includes(:followers).where(id: @alice.id).to_a
    queries = count_queries { users.first.followers.to_a }

    assert_equal 0, queries
    assert_equal 2, users.first.followers.size
  end

  private

  def count_queries(&)
    count = 0
    counter = ->(*, payload) { count += 1 unless payload[:name] == 'SCHEMA' }
    ActiveSupport::Notifications.subscribed(counter, 'sql.active_record', &)
    count
  end
end
