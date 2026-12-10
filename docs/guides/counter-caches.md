# Counter caches

```bash
bin/rails g followability:counter_cache User
bin/rails db:migrate
```

```ruby
class User < ApplicationRecord
  followability counter_cache: true
end

alice.follow(bob)
alice.following_count # => 1 (updated in memory, no reload needed)
bob.reload.followers_count # => 1
```

- Counts include accepted follows of every type; pending requests don't count.
- Updates are atomic SQL increments inside the action's transaction, so concurrent follows
  don't lose updates.
- Accepting, unfollowing, removing a follower, blocking and destroying a record all keep the
  counts correct.

## Recomputing

Counters drift when rows are changed outside followability, for example with `delete_all`
in a console or a manual SQL fix. To recompute them:

```ruby
User.reset_followability_counters                   # every user, one UPDATE statement
User.where(id: ids).reset_followability_counters    # a subset
user.reset_followability_counters!                  # one record, reloaded
```

A nightly job is cheap insurance:

```ruby
class ResetFollowCountersJob < ApplicationJob
  def perform = User.reset_followability_counters
end
```

## Missing columns

Declaring `counter_cache: true` without the columns raises
`Followability::ConfigurationError` on the first follow, and the message names the
generator to run.
