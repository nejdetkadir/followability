[![Gem Version](https://badge.fury.io/rb/followability.svg)](https://badge.fury.io/rb/followability)
[![test](https://github.com/nejdetkadir/followability/actions/workflows/test.yml/badge.svg)](https://github.com/nejdetkadir/followability/actions/workflows/test.yml)
[![rubocop](https://github.com/nejdetkadir/followability/actions/workflows/rubocop.yml/badge.svg)](https://github.com/nejdetkadir/followability/actions/workflows/rubocop.yml)

# Followability

Follows, follow requests, blocks and mutes for Active Record models.

```ruby
class User < ApplicationRecord
  followability
end

alice.follow(bob)          # => #<Followability::Result action=:follow status=:following>
alice.following?(bob)      # => true
bob.followers              # => [alice]
bob.block(alice)           # removes follows in both directions
alice.follow(bob).message  # => "This user has blocked you."
```

- **Public and private accounts.** Follows are direct by default. A target can require
  approval, and then a follow becomes a request it can accept or decline.
- **Block and mute.** A block removes existing follows in both directions and prevents new
  ones. A mute changes nothing about follows and is there for filtering feeds.
- **Friendship mode.** Accepting a request creates a mutual follow, and unfollowing removes
  both directions.
- **Any model can follow any model.** For example, users can follow users and companies.
  STI subclasses are handled.
- **Counter caches** (optional) are updated atomically and can be recomputed.
- **Events** go through `ActiveSupport::Notifications` once the transaction commits, which
  makes them a good place for notifications, Turbo Streams or jobs.
- **Data integrity.** A unique index allows one row per relationship, and concurrent
  requests can't create duplicates.

## Requirements

- Ruby >= 3.2
- Active Record >= 7.2 (Rails 7.2, 8.0, 8.1). Tested on SQLite, PostgreSQL and MySQL.

## Installation

```bash
bundle add followability
bin/rails generate followability:install
bin/rails db:migrate
```

Upgrading from 1.x? See [docs/upgrading-to-2.0.md](docs/upgrading-to-2.0.md). The API, the
schema and the defaults changed, and `rails g followability:upgrade` migrates your data.

## Quick start

```ruby
class User < ApplicationRecord
  followability

  # Optional: private accounts approve follows.
  def follow_approval_required?(follower)
    private_account?
  end
end
```

Every action returns a `Followability::Result`:

```ruby
result = alice.follow(bob)
result.success?      # => true
result.status        # => :following, or :requested when bob requires approval
result.relationship  # => #<Followability::Relationship ...>

result = alice.follow(alice)
result.success?      # => false
result.error         # => :self
result.message       # => "You can't do this to yourself."
```

> A `Result` is always truthy. Write `if user.follow(other).success?`, not
> `if user.follow(other)`.

Bang methods raise instead of returning a failed result:

```ruby
alice.follow!(bob)  # raises Followability::BlockedError if bob blocks alice
```

In a controller:

```ruby
def create
  result = current_user.follow(User.find(params[:user_id]))

  if result.success?
    redirect_back fallback_location: root_path,
                  notice: result.status == :requested ? "Request sent" : "Following"
  else
    redirect_back fallback_location: root_path, alert: result.message
  end
end
```

## API at a glance

| Actions | Predicates (never raise, `false` for `nil`) | Lists (chainable relations) |
|---|---|---|
| `follow(target)` | `following?(r)` | `followers(type = self)` |
| `unfollow(target)` | `followed_by?(r)` | `following(type = self)` |
| `accept_follow_request(follower)` | `friends_with?(r)` | `friends` |
| `decline_follow_request(follower)` | `follow_requested?(r)` (I asked) | `incoming_follow_requests(type = self)` |
| `cancel_follow_request(target)` | `follow_request_from?(r)` (they asked) | `outgoing_follow_requests(type = self)` |
| `remove_follower(follower)` | `blocking?(r)` / `blocked_by?(r)` | `blocking` / `blockers` |
| `block(target)` / `unblock(target)` | `muting?(r)` / `muted_by?(r)` | `muting` |
| `mute(target)` / `unmute(target)` | | |

Every action has a bang variant (`follow!`, `block!`, ...).

Class scopes for feeds and suggestions:

```ruby
Post.where(user: User.followed_by(current_user))
User.followers_of(bob)

User.where.not(id: current_user)
    .not_blocked_by(current_user)    # people I block
    .not_blocking(current_user)      # people who block me
    .not_muted_by(current_user)
```

The full reference, with every status, error code and event, is in
[docs/api.md](docs/api.md).

## Options

```ruby
followability can_follow: %w[User Company],  # types this model may follow (default: itself)
              friendship: true,              # accepting creates a mutual follow
              counter_cache: true            # followers_count / following_count columns
```

Counter caches need two columns: `bin/rails g followability:counter_cache User`.

## Events

```ruby
# config/initializers/followability.rb
Followability.subscribe(:follow_requested) do |event|
  FollowRequestNotifier.with(follower: event.payload[:actor]).deliver(event.payload[:target])
end
```

The events are `follow`, `follow_requested`, `follow_request_accepted`,
`follow_request_declined`, `follow_request_cancelled`, `unfollow`, `follower_removed`,
`block`, `unblock`, `mute` and `unmute`. Each payload is `{ actor:, target:, relationship: }`.

## Guides

- [Getting started](docs/getting-started.md)
- [Concepts: data model, results, errors](docs/concepts.md)
- [API reference](docs/api.md)
- Recipes:
  - [Public and private accounts (Instagram-style)](docs/guides/private-accounts.md)
  - [Friendships (Facebook-style)](docs/guides/friendships.md)
  - [Blocking and muting](docs/guides/blocking-and-muting.md)
  - [Feeds, suggestions and avoiding N+1](docs/guides/feeds-and-queries.md)
  - [Notifications and Turbo Streams](docs/guides/notifications.md)
  - [Following other models](docs/guides/cross-model.md)
  - [Counter caches](docs/guides/counter-caches.md)
  - [Controllers and JSON APIs](docs/guides/controllers.md)
  - [Testing your app](docs/guides/testing.md)
- [Upgrading from 1.x](docs/upgrading-to-2.0.md)

## Using an AI coding assistant?

[`llms.txt`](llms.txt) indexes the docs, and [`llms-full.txt`](llms-full.txt) contains all
of them in one file. Give either to your assistant so it uses the 2.0 API instead of
guessing from 1.x examples. Contributors' agents should read [AGENTS.md](AGENTS.md).

## Development

```bash
bin/setup
bundle exec rake                               # tests + rubocop
DB=postgresql bundle exec rake test            # needs DATABASE_URL or a local postgres
RAILS_VERSION="~> 7.2.0" bundle update && bundle exec rake test
```

See [CONTRIBUTING.md](CONTRIBUTING.md).

## Credits

[@Deanout](https://github.com/Deanout)'s
[Friend Request And Followers](https://www.youtube.com/watch?v=UVa1QPaITQM) video introduced
many people to this gem. It shows the 1.x API; the
[upgrade guide](docs/upgrading-to-2.0.md) maps every 1.x method used there to its 2.0
equivalent.

## License

MIT. See [LICENSE](LICENSE). Everyone interacting with the project is expected to follow the
[code of conduct](CODE_OF_CONDUCT.md).
