# Friendships (Facebook-style)

In friendship mode, a relationship is mutual: accepting a request makes both records follow
each other, and ending it removes both directions.

```ruby
class User < ApplicationRecord
  followability friendship: true

  # Friend requests need approval.
  def follow_approval_required?(_follower)
    true
  end
end
```

```ruby
alice.follow(bob)                  # friend request (status :requested)
bob.accept_follow_request(alice)   # both directions are now accepted
alice.friends_with?(bob)           # => true
alice.friends                      # => [bob]
alice.unfollow(bob)                # "unfriend": removes both directions
bob.remove_follower(alice)         # the same, from bob's side
```

If both send a request before either accepts, accepting one request upgrades the other, so
two accepted rows remain and no duplicates.

Without friendship mode you can still ask for mutual follows. `friends` and `friends_with?`
work in every mode; they just don't create the reverse follow for you.

## Replacing the 1.x tutorial helpers

The 1.x tutorial code (`make_it_a_friend_request` / `make_it_a_unfriend_request`) sent a
request back and auto-accepted it. That is now `friendship: true` with no extra code.
