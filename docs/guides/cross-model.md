# Following other models

```ruby
class User < ApplicationRecord
  followability can_follow: %w[User Company Tag]
end

class Company < ApplicationRecord
  followability
end

class Tag < ApplicationRecord
  followability can_follow: [] # can be followed, follows nothing
end
```

Every model that is followed must declare `followability`. `can_follow` lists what the
declaring model may follow; it defaults to the model itself.

```ruby
alice.follow(acme)              # => status :following
alice.following                 # Users only (the declaring class)
alice.following(Company)        # => [acme]
alice.following("Tag")
acme.followers(User)            # => [alice]
Company.followed_by(alice)      # => [acme]
acme.follow(alice).error        # => :not_followable (Company can only follow companies)
```

Blocks and mutes work between any two followability models, whatever `can_follow` says.

The approval hook lives on the target, so a company can require approval on its own:

```ruby
class Company < ApplicationRecord
  followability
  def follow_approval_required?(follower) = invite_only?
end
```

## STI

Declare `followability` on the base class. Rows store the base class name, as Active Record
does for polymorphic associations, and subclass queries filter by type:

```ruby
class Admin < User; end

bob.followers               # Users, including Admins (instantiated as Admin)
bob.followers(Admin)        # Admins only
Admin.followers_of(bob)     # Admins only
```

## Counters

Counter caches count accepted follows of every type, so `alice.following_count` includes
companies and tags.
