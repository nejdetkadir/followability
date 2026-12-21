# Upgrading from 1.x to 2.0

2.0 is a clean break. Every 1.x method name changed, so old code fails loudly with
`NoMethodError` instead of misbehaving quietly. Budget time to update the call sites; the
data migration itself is generated for you.

## What changed and why

| 1.x | 2.0 | why |
|---|---|---|
| every follow is a request | follows are direct unless `follow_approval_required?` returns true | 14 of the 33 apps we found (plus 2 in commented-out code) faked a direct follow by sending and accepting in one action |
| actions return `true`/`false` and write to `model.errors` | actions return a `Followability::Result`; `!` variants raise | errors no longer pollute the user record, and results carry status and message |
| model-method callbacks (`follow_request_sent_to_me`, ...) | `ActiveSupport::Notifications` events after commit | the callbacks took two arguments but the docs showed one (#17), and they ran inside the transaction |
| a block left existing follows in place | a block removes follows and requests in both directions | |
| `unfollow` raised on 1.1.1, and tutorials replaced it with code that also deleted blocks | `unfollow` removes your own follow or pending request only | |
| no unique index; duplicates possible | one row per (actor, target, kind), enforced by the database | |
| same-class associations only; STI broken | `can_follow:`, type-aware readers, STI-safe | |
| — | mute, friendship mode, counter caches, class scopes | |
| Ruby >= 2.7, Rails >= 7.0 (1.1.2) | Ruby >= 3.2, Active Record >= 7.2 | |

## Steps

1. **Upgrade Rails to 7.2 or newer first.** followability 1.1.2 supports Rails 7.0 to 8.1,
   so you can do this before touching the gem.
2. **Back up the database.** The data migration deletes rows that break the 2.0 rules (see
   step 4).
3. **Update the gem:**
   ```ruby
   gem "followability", "~> 2.0"
   ```
4. **Generate and run the data migration:**
   ```bash
   bin/rails g followability:upgrade
   bin/rails db:migrate
   ```
   It converts every row (`requested` → follow/requested, `following` → follow/accepted,
   `blocked` → block). It also deletes, in this order:
   - rows with no status;
   - rows where a record relates to itself;
   - duplicate rows, keeping the accepted one and then the oldest;
   - follows between two records when either blocks the other.

   Then it replaces the old indexes with the unique index. `db:rollback` restores the 1.x
   shape, except for mutes created since and the deleted rows.
5. **Update your code** using the tables below. To find the call sites:
   ```bash
   grep -rnE "send_follow_request_to|accept_follow_request_of|decline_follow_request_of|remove_follow_request_for|mutual_following_with\?|sent_follow_request_to\?|blocked\?\(|myself\?|follow_requests|pending_requests|followerable_relationships|followable_relationships|\.blocks\b|_by_me|_by_someone|followability_triggered" app lib
   ```
6. **Decide on approval.** To keep the 1.x behaviour (every follow is a request), add:
   ```ruby
   def follow_approval_required?(_follower) = true
   ```
7. **Move callbacks to event subscribers** (see [Callbacks → events](#callbacks--events)).
8. **Delete tutorial workarounds.** These are no longer needed:
   - an `unfollow` override that runs `followerable_relationships.where(...).destroy_all`;
   - `make_it_a_friend_request` / `make_it_a_unfriend_request` helpers (use
     `followability friendship: true`);
   - code that removes follows after a block.
9. **Delete `config/locales/followability.en.yml`** if you copied it in 1.x. The keys changed
   and locales now load from the gem. Run `rails g followability:install --locales` to
   customize the new ones.
10. **Optional:** add counter caches (`rails g followability:counter_cache User`) and replace
    `followers.count` in views.

## Method mapping

| 1.x | 2.0 |
|---|---|
| `send_follow_request_to(u)` | `follow(u)` (returns `:requested` only if `u.follow_approval_required?` is true) |
| `accept_follow_request_of(u)` | `accept_follow_request(u)` |
| `decline_follow_request_of(u)` | `decline_follow_request(u)` |
| `remove_follow_request_for(u)` | `cancel_follow_request(u)`, or `unfollow(u)`, which also withdraws requests |
| `unfollow(u)` | `unfollow(u)` |
| `following?(u)` | `following?(u)` (now `false` for `nil`) |
| `mutual_following_with?(u)` | `friends_with?(u)` |
| `sent_follow_request_to?(u)` | `follow_requested?(u)` |
| `block(u)` / `unblock(u)` | `block(u)` / `unblock(u)` (now return a `Result`) |
| `blocked?(u)` | `blocking?(u)` |
| `blocked_by?(u)` | `blocked_by?(u)` |
| `myself?(u)` | removed; compare with `==` |
| `follow_requests` (incoming rows) | `incoming_follow_requests` (records), or `incoming_followability_relationships.follow.requested` (rows) |
| `pending_requests` (outgoing rows) | `outgoing_follow_requests` (records), or `outgoing_followability_relationships.follow.requested` (rows) |
| `followerable_relationships` | `outgoing_followability_relationships` |
| `followable_relationships` | `incoming_followability_relationships` |
| `followers` / `following` | unchanged |
| `blocks` | `blocking` |
| `blockers` | unchanged |
| `Followability::Relationship::STATUSES`, `status: :blocked` / `:following` | `kind` (`follow`/`block`/`mute`) and `status` (`requested`/`accepted`) |

## Return values

```ruby
# 1.x
if current_user.send_follow_request_to(user)
  redirect_to user
else
  redirect_to user, alert: current_user.errors.full_messages.to_sentence
end

# 2.0
result = current_user.follow(user)
if result.success?
  redirect_to user
else
  redirect_to user, alert: result.message
end
```

A `Result` is always truthy. `if current_user.follow(user)` is always true, so check
`success?`.

## Callbacks → events

| 1.x callback (on the model) | 2.0 event | who is `actor` |
|---|---|---|
| `follow_request_sent_to_someone` / `follow_request_sent_to_me` | `follow_requested` (or `follow` for direct follows) | the follower |
| `follow_request_accepted_by_me` / `_by_someone` | `follow_request_accepted` | the record that accepted |
| `follow_request_declined_by_me` / `_by_someone` | `follow_request_declined` | the record that declined |
| `follow_request_removed_by_me` / `_by_someone` | `follow_request_cancelled` | the requester |
| `unfollowed_by_me` / `_by_someone` | `unfollow` (`follower_removed` when the followed record removes the follower) | who unfollowed |
| `followable_blocked_by_me` / `_by_someone` | `block` | the blocker |
| `followable_unblocked_by_me` / `_by_someone` | `unblock` | the blocker |
| `followability_triggered` | `Followability.subscribe { ... }` (all events) | |

```ruby
# 1.x
class User < ApplicationRecord
  followability

  def follow_request_sent_to_me(record, _callback_name)
    Notifications::FollowRequestJob.perform_later(from_id: record.id, to_id: id)
  end
end

# 2.0 (config/initializers/followability.rb)
Rails.application.config.after_initialize do
  Followability.subscribe(:follow_requested) do |event|
    Notifications::FollowRequestJob.perform_later(from_id: event.payload[:actor].id,
                                                  to_id: event.payload[:target].id)
  end
end
```

Events fire after commit, so jobs no longer run before the row is visible.

## Error messages

| 1.x key | 2.0 key |
|---|---|
| `followability.errors.follow.*.myself`, `followability.errors.block.*.myself` | `followability.errors.self` |
| `...send_follow_request_to.blocked_by` | `followability.errors.blocked_by` |
| `...send_follow_request_to.blocked` | `followability.errors.blocked` |
| `...send_follow_request_to.following` | `followability.errors.already_following` |
| `...send_follow_request_to.already_sent` | `followability.errors.already_requested` |
| `...block.already_blocked` | `followability.errors.already_blocking` |
| `...*.empty_relation` | `not_following`, `no_request` or `not_blocking` |

## Using an AI assistant for the upgrade

Give it [`llms-full.txt`](../llms-full.txt) and a prompt like:

> Upgrade this app from followability 1.x to 2.0 following docs/upgrading-to-2.0.md.
> Replace every 1.x method using the method mapping table, move model callbacks to
> `Followability.subscribe` in an initializer, replace truthiness checks with `.success?`,
> delete the tutorial workarounds listed in step 8, and run the test suite.
