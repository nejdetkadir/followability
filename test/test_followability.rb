# frozen_string_literal: true

require 'test_helper'

class TestFollowability < Minitest::Test
  def setup
    Followability::Relationship.delete_all
    User.delete_all
    @alice = User.create!(name: 'alice')
    @bob = User.create!(name: 'bob')
  end

  def test_that_it_has_a_version_number
    refute_nil ::Followability::VERSION
  end

  def test_relationship_status_enum_loads
    assert_equal({ 'requested' => 0, 'blocked' => 1, 'following' => 2 }, Followability::Relationship.statuses)
  end

  def test_follow_request_accept_and_unfollow
    assert @alice.send_follow_request_to(@bob)
    assert @alice.sent_follow_request_to?(@bob)
    assert @bob.accept_follow_request_of(@alice)
    assert @alice.following?(@bob)
    assert_includes @bob.followers, @alice

    assert @alice.unfollow(@bob)
    refute @alice.following?(@bob)
  end

  def test_locales_are_loaded_without_copying_them
    assert_equal 'You can not run this action for yourself',
                 I18n.t('followability.errors.follow.unfollow.myself')
  end

  def test_accept_callbacks_receive_the_other_participant
    @alice.send_follow_request_to(@bob)
    @bob.accept_follow_request_of(@alice)

    assert_equal [[:follow_request_accepted_by_me, @alice]], @bob.callback_calls
    assert_equal [[:follow_request_accepted_by_someone, @bob]], @alice.callback_calls
  end
end
