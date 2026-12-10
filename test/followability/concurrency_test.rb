# frozen_string_literal: true

require 'test_helper'

# Pauses an action right after it has locked both participants, so a second
# action can be started while the first one holds the locks.
module PauseAfterLock
  private

  def lock_participants!
    super
    gate = Thread.current[:followability_gate]
    return unless gate

    Thread.current[:followability_gate] = nil
    gate[:locked] << true
    gate[:release].pop
  end
end
Followability::Model::Operation.prepend(PauseAfterLock)

# Runs on PostgreSQL and MySQL. SQLite serializes write transactions itself.
class ConcurrencyTest < Followability::TestCase
  def setup
    skip 'row locks need PostgreSQL or MySQL' if ActiveRecord::Base.connection.adapter_name =~ /sqlite/i
    super
    @alice = user('alice')
    @bob = user('bob', private_account: true)
  end

  def test_double_unfollow
    @bob.update!(private_account: false)
    @alice.follow!(@bob)

    first, second, waited = race(-> { fresh(@alice).unfollow(fresh(@bob)) },
                                 -> { fresh(@alice).unfollow(fresh(@bob)) })

    assert waited, 'the second action should wait for the first'
    assert_equal :unfollowed, first.status
    assert_equal :not_following, second.error
    assert_counts followers: 0, following: 0
  end

  def test_double_accept
    @alice.follow!(@bob)

    first, second, = race(-> { fresh(@bob).accept_follow_request(fresh(@alice)) },
                          -> { fresh(@bob).accept_follow_request(fresh(@alice)) })

    assert_equal :accepted, first.status
    assert_equal :no_request, second.error
    assert_counts followers: 1, following: 1
  end

  def test_accept_racing_block
    @alice.follow!(@bob)

    events = capture_events do
      race(-> { fresh(@bob).accept_follow_request(fresh(@alice)) }, -> { fresh(@alice).block(fresh(@bob)) })
    end

    assert_equal 0, Followability::Relationship.follow.count
    assert_equal %i[follow_request_accepted block], events.map(&:first)
    assert_counts followers: 0, following: 0
  end

  def test_follow_racing_block
    @bob.update!(private_account: false)

    first, second, = race(-> { fresh(@alice).follow(fresh(@bob)) }, -> { fresh(@bob).block(fresh(@alice)) })

    assert_equal :following, first.status
    assert_equal :blocked, second.status
    refute @alice.following?(@bob), 'the block must remove the follow that won the race'
    assert @bob.blocking?(@alice)
  end

  def test_block_racing_follow
    @bob.update!(private_account: false)

    _, second, = race(-> { fresh(@bob).block(fresh(@alice)) }, -> { fresh(@alice).follow(fresh(@bob)) })

    assert_equal :blocked_by, second.error
  end

  def test_mutual_blocks_do_not_deadlock
    @alice.follow!(@bob)
    @bob.update!(private_account: false)
    @bob.follow!(@alice)

    first, second, = race(-> { fresh(@alice).block(fresh(@bob)) }, -> { fresh(@bob).block(fresh(@alice)) })

    assert_equal %i[blocked blocked], [first.status, second.status]
    assert_equal 2, Followability::Relationship.block.count
    assert_equal 0, Followability::Relationship.follow.count
  end

  private

  # Starts +first+, waits until it holds the locks, starts +second+ and checks
  # that it waits before releasing +first+.
  def race(first, second)
    gate = { locked: Queue.new, release: Queue.new }
    thread1 = in_thread { Thread.current[:followability_gate] = gate; first.call } # rubocop:disable Style/Semicolon
    gate[:locked].pop
    thread2 = in_thread { second.call }
    waited = thread2.join(0.5).nil?
    gate[:release] << true
    [thread1.value, thread2.value, waited]
  end

  def in_thread(&block)
    Thread.new { ActiveRecord::Base.connection_pool.with_connection(&block) }
  end

  def fresh(record)
    record.class.find(record.id)
  end

  def assert_counts(followers:, following:)
    assert_equal followers, @bob.reload.followers_count, 'bob followers_count'
    assert_equal following, @alice.reload.following_count, 'alice following_count'
  end
end
