# API reference

All examples assume:

```ruby
class User < ApplicationRecord
  followability
end
```

- [Declaration](#declaration)
- [Approval hook](#approval-hook)
- [Actions](#actions)
- [Predicates](#predicates)
- [Lists](#lists)
- [Class scopes](#class-scopes)
- [Counter caches](#counter-caches)
- [Events](#events)
- [Followability::Relationship](#followabilityrelationship)
- [Generators](#generators)

## Declaration

```ruby
followability(can_follow: nil, friendship: false, counter_cache: false)
```

| option | default | effect |
|---|---|---|
| `can_follow` | the model itself | the classes, or class names, this model may follow. Blocks and mutes work with any followability model regardless. |
| `friendship` | `false` | accepting a request, or a direct follow, also creates the reverse follow. `unfollow` and `remove_follower` remove both directions. It applies only between records of the same type. |
| `counter_cache` | `false` | maintain the `followers_count` and `following_count` columns |

- `Model.followability?` returns `true` for declared models (and their STI subclasses) and
  `false` for any other Active Record model.
- Declaring twice, on an STI subclass, or on a model that already defines one of the
  methods or associations followability adds, raises `Followability::ConfigurationError`.
- Destroying a record destroys its relationship rows one by one, so counter caches and
  validations stay right. For accounts with very many followers, do that in a background
  job.

## Approval hook

```ruby
def follow_approval_required?(follower) # default: false
  private_account? && !follower.admin?
end
```

The hook is defined on the **target**. When it returns true, `follow` creates a request
instead of an accepted follow.

## Actions

Every action returns a `Followability::Result` (see [concepts.md](concepts.md#results)).
`action!` returns the same result on success and raises a `Followability::ActionError`
subclass on failure.

| action | effect | success `status` | event |
|---|---|---|---|
| `follow(target)` | accepted follow, or a request if the target requires approval | `:following` / `:requested` | `follow` / `follow_requested` |
| `unfollow(target)` | removes my follow or my pending request (both directions in friendship mode) | `:unfollowed` | `unfollow` / `follow_request_cancelled` |
| `accept_follow_request(follower)` | request → accepted | `:accepted` | `follow_request_accepted` |
| `decline_follow_request(follower)` | deletes the incoming request | `:declined` | `follow_request_declined` |
| `cancel_follow_request(target)` | deletes my outgoing request | `:cancelled` | `follow_request_cancelled` |
| `remove_follower(follower)` | deletes their accepted follow on me (both directions in friendship mode) | `:removed` | `follower_removed` |
| `block(target)` | creates a block and deletes follows and requests both ways | `:blocked` | `block` |
| `unblock(target)` | deletes my block | `:unblocked` | `unblock` |
| `mute(target)` | creates a mute | `:muted` | `mute` |
| `unmute(target)` | deletes my mute | `:unmuted` | `unmute` |

Possible errors per action (in addition to `:self`, `:invalid_target` and `:record_invalid`,
which any action can return):

| action | errors |
|---|---|
| `follow` | `:not_followable`, `:blocked`, `:blocked_by`, `:already_following`, `:already_requested` |
| `unfollow` | `:not_following` |
| `accept_follow_request`, `decline_follow_request`, `cancel_follow_request` | `:no_request` |
| `remove_follower` | `:not_follower` (a pending request is not a follower; decline it) |
| `block` / `unblock` | `:already_blocking` / `:not_blocking` |
| `mute` / `unmute` | `:already_muting` / `:not_muting` |

## Predicates

They return `false` for `nil`, unsaved records, strings or non-followability records, and
never raise.

| predicate | true when |
|---|---|
| `following?(r)` | I follow `r` (accepted) |
| `followed_by?(r)` | `r` follows me (accepted) |
| `friends_with?(r)` | both of the above |
| `follow_requested?(r)` | I sent `r` a pending request |
| `follow_request_from?(r)` | `r` sent me a pending request |
| `blocking?(r)` / `blocked_by?(r)` | I block `r` / `r` blocks me |
| `muting?(r)` / `muted_by?(r)` | I mute `r` / `r` mutes me |

Each predicate runs one `EXISTS` query. For lists, use the `*_ids` readers instead; see
[feeds-and-queries.md](guides/feeds-and-queries.md).

## Lists

All lists are chainable `ActiveRecord::Relation`s.

| reader | records |
|---|---|
| `followers(type = nil)` | accepted followers |
| `following(type = nil)` | accepted follows |
| `incoming_follow_requests(type = nil)` | records that requested to follow me |
| `outgoing_follow_requests(type = nil)` | records I requested to follow |
| `friends` | mutual accepted follows (same class) |
| `blocking` / `blockers` | records I block / that block me |
| `muting` | records I mute |
| `outgoing_followability_relationships` / `incoming_followability_relationships` | the raw `Followability::Relationship` rows |

The associations are read-only; writers such as `<<`, `delete`, `clear` and `following=`
raise `Followability::Error`.

Without an argument, `followers`, `following`, `incoming_follow_requests`,
`outgoing_follow_requests`, `blocking`, `blockers` and `muting` are `has_many :through`
associations of the declaring class. So `includes(:followers)` and `following_ids` work.
Pass a class or class name to read another type: `user.following(Company)`,
`company.followers("User")`. For an STI subclass, such as `bob.followers(Admin)`, only that
subclass is returned.

## Class scopes

| scope | records |
|---|---|
| `followed_by(actor)` | records `actor` follows (accepted) |
| `followers_of(target)` | records that follow `target` (accepted) |
| `not_blocked_by(actor)` | excludes records `actor` blocks |
| `not_blocking(target)` | excludes records that block `target` |
| `not_muted_by(actor)` | excludes records `actor` mutes |

With `nil`, `followed_by` and `followers_of` return `none`, and the `not_*` scopes return
`all`. The scopes chain with each other and with any other conditions.

## Counter caches

With `counter_cache: true`:

- the model needs `followers_count` and `following_count` integer columns
  (`rails g followability:counter_cache User` adds and backfills them);
- counts include accepted follows of every type;
- updates are atomic (`UPDATE ... SET count = count + 1`) and run inside the action's
  transaction, and loaded actor or target objects are updated in memory too;
- `User.reset_followability_counters` recomputes the counts for any scope and returns the
  number of rows; `user.reset_followability_counters!` recomputes one record and reloads it.

## Events

Published through `ActiveSupport::Notifications` as `"<event>.followability"` after every
surrounding transaction commits:

`follow`, `follow_requested`, `follow_request_accepted`, `follow_request_declined`,
`follow_request_cancelled`, `unfollow`, `follower_removed`, `block`, `unblock`, `mute`,
`unmute`.

The payload is `{ actor:, target:, relationship: }`, where `actor` performed the action. For
`follow_request_accepted`, the actor is the record that accepted. For destroy events,
`relationship` is the deleted (frozen) row.

```ruby
Followability.subscribe(:follow) { |event| ... }   # one event
Followability.subscribe { |event| ... }            # all followability events
Followability.event_name(:follow)                  # => "follow.followability"
```

`subscribe` returns the subscriber; pass it to `ActiveSupport::Notifications.unsubscribe`.
Failed actions publish nothing.

## Followability::Relationship

An Active Record model on `followability_relationships`.

- `kind` enum: `follow`, `block`, `mute`. Scopes are `Relationship.follow`,
  `Relationship.block` and `Relationship.mute`.
- `status` enum: `requested`, `accepted`. Scopes are `Relationship.requested` and
  `Relationship.accepted`.
- `actor` / `target`: aliases for `followerable` / `followable`.
- Validations: only follows may be requested, and the actor can't be the target.

## Generators

| command | creates |
|---|---|
| `rails g followability:install [--primary-key-type=uuid] [--locales]` | the table migration, and optionally the locale files |
| `rails g followability:upgrade` | a migration that converts 1.x data (see [upgrading-to-2.0.md](upgrading-to-2.0.md)) |
| `rails g followability:counter_cache User` | a migration that adds and backfills the counter columns |
