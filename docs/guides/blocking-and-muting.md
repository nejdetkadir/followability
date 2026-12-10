# Blocking and muting

## Block

```ruby
alice.block(bob)
```

- deletes `alice → bob` and `bob → alice` follows and pending requests, in one transaction;
- prevents new follows in either direction (`:blocked` for alice, `:blocked_by` for bob);
- is lifted only by `alice.unblock(bob)`. If bob also blocks alice, each block is separate.

```ruby
alice.blocking?(bob)   # alice blocks bob
bob.blocked_by?(alice)
alice.blocking         # users alice blocks
alice.blockers         # users who block alice
```

Unblocking doesn't restore the deleted follows.

## Mute

```ruby
alice.mute(bob)
alice.muting?(bob)
alice.muting
```

A mute doesn't change follows: alice still follows bob and bob doesn't know. Use it to hide
content:

```ruby
Post.where(user: User.followed_by(current_user).not_muted_by(current_user))
```

## Hiding blocked users everywhere

```ruby
class User < ApplicationRecord
  followability

  scope :visible_to, lambda { |viewer|
    viewer ? not_blocked_by(viewer).not_blocking(viewer) : all
  }
end

User.visible_to(current_user)
Comment.where(user: User.visible_to(current_user))
```

## Showing why an action failed

```ruby
result = alice.follow(bob)
result.error   # => :blocked_by
result.message # => "This user has blocked you."
```

Many apps prefer not to reveal blocks. In that case, map `:blocked_by` to a generic message
of your own, or override `followability.errors.blocked_by` in your locale files.
