# Testing your app

## Model and request tests

Followability is ordinary Active Record, so test it through your models:

```ruby
test "private accounts receive requests" do
  bob = users(:bob)
  bob.update!(private_account: true)

  result = users(:alice).follow(bob)

  assert_predicate result, :success?
  assert_equal :requested, result.status
  assert users(:alice).follow_requested?(bob)
end
```

## Fixtures

```yaml
# test/fixtures/followability/relationships.yml
alice_follows_bob:
  followerable: alice (User)
  followable: bob (User)
  kind: follow
  status: accepted

carol_blocks_alice:
  followerable: carol (User)
  followable: alice (User)
  kind: block
  status: accepted
```

The fixture file lives at `followability/relationships.yml`, matching the
`Followability::Relationship` class. With counter caches, set `followers_count` and
`following_count` in the user fixtures, or call `User.reset_followability_counters` in
`setup`.

## Events

Events are published after the surrounding transactions commit. Rails' transactional tests
(`use_transactional_tests = true`, the default) are handled by Active Record: events still
fire right after the action. We verified this on Rails 8.1. Capture them like this:

```ruby
test "notifies on follow" do
  names = []
  subscriber = Followability.subscribe { |event| names << event.name }

  users(:alice).follow(users(:bob))

  assert_equal ["follow.followability"], names
ensure
  ActiveSupport::Notifications.unsubscribe(subscriber)
end
```

If your subscribers enqueue jobs, `assert_enqueued_with` works as usual.
