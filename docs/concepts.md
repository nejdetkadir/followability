# Concepts

## Actors, targets and relationships

Every relationship has an **actor** (who follows, blocks or mutes) and a **target**. They
live in one table:

| column | meaning |
|---|---|
| `followerable_type`, `followerable_id` | the actor (polymorphic) |
| `followable_type`, `followable_id` | the target (polymorphic) |
| `kind` | `follow`, `block` or `mute` |
| `status` | `requested` or `accepted` (only follows can be `requested`) |
| `created_at`, `updated_at` | when the relationship was created and last changed |

A unique index on `(actor, target, kind)` allows at most one follow, one block and one mute
per ordered pair. "Requested" and "accepted" can never coexist, and duplicate rows can't be
created, even by concurrent requests.

The rows are `Followability::Relationship` records. `relationship.actor` and
`relationship.target` return the two records. The raw rows are available through
`incoming_followability_relationships` and `outgoing_followability_relationships`, for
example to show "requested 3 days ago".

## Rules

- A follow is **accepted** right away unless the target's
  `follow_approval_required?(follower)` returns true, in which case it is **requested**.
- A **block** deletes follows and requests in both directions and prevents new follows
  either way. Two records can block each other, and each block is lifted only by its own
  `unblock`.
- A **mute** doesn't affect follows. Use it to filter feeds (`not_muted_by`).
- Nobody can follow, block or mute themselves. Identity compares the polymorphic base class
  and the id, so `User#1` and `Company#1` are different records.
- In **friendship mode**, accepting a request (or a direct follow) creates the reverse
  follow, and `unfollow` / `remove_follower` remove both directions.

## Results

Actions return a frozen `Followability::Result`:

| method | value |
|---|---|
| `success?` / `failure?` | outcome |
| `status` | on success: `:following`, `:requested`, `:unfollowed`, `:accepted`, `:declined`, `:cancelled`, `:removed`, `:blocked`, `:unblocked`, `:muted`, `:unmuted` |
| `error` | on failure: an error code (see below) |
| `message` | the translated error message, or `nil` |
| `relationship` | the row that was created, updated or destroyed |
| `action`, `actor`, `target` | what was attempted |
| `event` | the event that was published |
| `to_error` | the exception a bang method raises |

A `Result` is always truthy, so check `success?`.

## Error codes

| code | raised by bang methods as | when |
|---|---|---|
| `:self` | `Followability::SelfActionError` | actor and target are the same record |
| `:invalid_target` | `Followability::InvalidTargetError` | the target is nil, unsaved, or not a followability model |
| `:not_followable` | `Followability::InvalidTargetError` | the target's type isn't in `can_follow` |
| `:blocked` | `Followability::BlockedError` | you block the target |
| `:blocked_by` | `Followability::BlockedError` | the target blocks you |
| `:already_following`, `:already_requested`, `:already_blocking`, `:already_muting` | `Followability::AlreadyExistsError` | the relationship exists |
| `:not_following`, `:no_request`, `:not_follower`, `:not_blocking`, `:not_muting` | `Followability::NotFoundError` | nothing to remove |
| `:record_invalid` | `Followability::ActionError` | the actor is unsaved, or validation failed (`result.relationship.errors`) |

All of these inherit from `Followability::ActionError`, which exposes `#code` and `#result`.
`Followability::ConfigurationError` is raised for invalid declarations, such as declaring
followability on an STI subclass or enabling `counter_cache` without the columns.

## Transactions and events

Each action runs in its own transaction, nested as a savepoint when you call it inside
yours. If two requests race for the same relationship, the loser gets an `:already_*`
result instead of an exception, and your outer transaction stays usable.

Events are published only after **all** surrounding transactions commit. If the transaction
rolls back, nothing is published. See [api.md#events](api.md#events).

## Messages

Messages live under `followability.errors.<code>` and interpolate `%{actor}` and `%{target}`
(the lowercase model name). English and Turkish ship with the gem. To add a language or
change the wording, copy the files with `rails g followability:install --locales`.
