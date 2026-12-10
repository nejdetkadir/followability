# frozen_string_literal: true

require 'test_helper'

class TypesTest < Followability::TestCase
  def test_cross_model_following
    alice = user('alice')
    acme = Company.create!(name: 'acme')

    assert_success alice.follow(acme), :following
    assert alice.following?(acme)
    assert_equal [acme], alice.following(Company).to_a
    assert_equal [acme], alice.following('Company').to_a
    assert_empty alice.following
    assert_equal [alice], acme.followers(User).to_a
    assert_empty acme.followers
    assert_equal [acme], Company.followed_by(alice).to_a
  end

  def test_types_outside_can_follow_are_rejected
    alice = user('alice')
    acme = Company.create!(name: 'acme')

    assert_failure acme.follow(alice), :not_followable
    assert_kind_of Followability::InvalidTargetError, acme.follow(alice).to_error
  end

  def test_same_id_in_different_tables_is_not_the_same_record
    alice = user('alice')
    acme = Company.create!(id: alice.id, name: 'acme')

    assert_success alice.follow(acme), :following
    assert_success alice.block(acme), :blocked
  end

  def test_sti_subclasses_use_the_base_class
    admin = Admin.create!(name: 'root')
    bob = user('bob', private_account: true)

    assert_success admin.follow(bob), :requested
    assert_success bob.accept_follow_request(admin), :accepted
    assert admin.following?(bob)
    assert_equal [admin], bob.followers.to_a
    assert_instance_of Admin, bob.followers.first
    assert_equal [admin], bob.followers(Admin).to_a
    assert_equal 'User', Followability::Relationship.sole.followerable_type
  end

  def test_sti_subclass_filters_by_type
    admin = Admin.create!(name: 'root')
    alice = user('alice')
    bob = user('bob')
    admin.follow(bob)
    alice.follow(bob)

    assert_equal [admin], Admin.followers_of(bob).to_a
    assert_equal 2, User.followers_of(bob).count
  end

  def test_declaring_on_an_sti_subclass_raises
    error = assert_raises(Followability::ConfigurationError) { Admin.followability }
    assert_match(/declare followability on User/, error.message)
  end

  def test_declaring_twice_raises
    assert_raises(Followability::ConfigurationError) { Company.followability }
  end

  def test_followability_predicate
    assert_predicate User, :followability?
    assert_predicate Admin, :followability?
    refute_predicate Post, :followability?
  end
end
