# frozen_string_literal: true

require 'test_helper'

class ResultTest < Followability::TestCase
  def setup
    super
    @alice = user('alice')
    @bob = user('bob')
  end

  def test_success
    result = @alice.follow(@bob)

    assert_predicate result, :success?
    refute_predicate result, :failure?
    assert_equal :follow, result.action
    assert_equal @alice, result.actor
    assert_equal @bob, result.target
    assert_nil result.error
    assert_nil result.message
    assert_predicate result, :frozen?
  end

  def test_failure_message
    @bob.block(@alice)

    result = @alice.follow(@bob)

    assert_equal 'This user has blocked you.', result.message
    I18n.with_locale(:tr) { assert_equal 'Bu hesap sizi engelledi.', result.message }
  end

  def test_every_error_has_a_translation_in_every_shipped_locale
    %i[en tr].each do |locale|
      Followability::Result::ERRORS.each do |error|
        assert I18n.exists?("followability.errors.#{error}", locale), "missing #{locale} translation for #{error}"
      end
    end
  end

  def test_bang_actions_return_the_result_on_success
    assert_equal :following, @alice.follow!(@bob).status
  end

  def test_bang_actions_raise_typed_errors
    @bob.block(@alice)

    error = assert_raises(Followability::BlockedError) { @alice.follow!(@bob) }
    assert_equal :blocked_by, error.code
    assert_equal 'This user has blocked you.', error.message
    assert_predicate error.result, :failure?

    assert_raises(Followability::SelfActionError) { @alice.block!(@alice) }
    assert_raises(Followability::NotFoundError) { @alice.unmute!(@bob) }
    assert_raises(Followability::InvalidTargetError) { @alice.mute!(nil) }
    @alice.mute!(@bob)
    assert_raises(Followability::AlreadyExistsError) { @alice.mute!(@bob) }
  end

  def test_every_action_has_a_bang_variant
    Followability::Model::Actions::ACTIONS.each do |action|
      assert_respond_to @alice, :"#{action}!"
    end
  end

  def test_unknown_error_codes_are_rejected
    assert_raises(ArgumentError) do
      Followability::Result.failure(action: :follow, error: :nope, actor: @alice, target: @bob)
    end
  end

  def test_relationship_validations
    relationship = Followability::Relationship.new(followerable: @alice, followable: @bob, kind: :block,
                                                   status: :requested)

    refute_predicate relationship, :valid?
    assert relationship.errors.added?(:status, :inclusion)

    self_follow = Followability::Relationship.new(followerable: @alice, followable: @alice, kind: :follow)

    refute_predicate self_follow, :valid?
  end
end
