# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project uses
[Semantic Versioning](https://semver.org/).

## [Unreleased]

## [2.0.0] - 2026-12-21

2.0.0 is a rewrite with a new API and schema. See
[docs/upgrading-to-2.0.md](docs/upgrading-to-2.0.md); `rails g followability:upgrade`
migrates 1.x data.

### Added

- Direct follows, with optional approval through `follow_approval_required?(follower)` on the
  target.
- `Followability::Result` return values and bang variants that raise typed errors
  (`SelfActionError`, `InvalidTargetError`, `BlockedError`, `AlreadyExistsError`,
  `NotFoundError`).
- Mute: `mute`, `unmute`, `muting?`, `muted_by?`, `muting`, `not_muted_by`.
- `remove_follower`, `cancel_follow_request`, `followed_by?`, `follow_request_from?` and
  `friends`.
- Friendship mode (`followability friendship: true`).
- Following other models (`can_follow:`) and type arguments on the readers.
- Class scopes: `followed_by`, `followers_of`, `not_blocked_by`, `not_blocking`,
  `not_muted_by`.
- Optional counter caches with `reset_followability_counters`.
- `ActiveSupport::Notifications` events, published after commit, and
  `Followability.subscribe`.
- Generators: `followability:upgrade` and `followability:counter_cache`, plus a
  `--primary-key-type` option for `followability:install` (UUID support).
- A Turkish locale.
- `Followability.parent_class` for apps whose models use a non-default database connection.
- `llms.txt` / `llms-full.txt`, `AGENTS.md`, RBS signatures and YARD documentation.
- CI on Ruby 3.2–4.0 × Rails 7.2–8.1 × SQLite, PostgreSQL and MySQL.

### Changed

- **Breaking:** every action and predicate was renamed (see the mapping table in the upgrade
  guide).
- **Breaking:** the schema now has `kind` (follow/block/mute) and `status`
  (requested/accepted) columns, with a unique index per (actor, target, kind).
- **Breaking:** a block now removes follows and requests in both directions.
- **Breaking:** errors are reported on the result instead of the model's `errors`.
- **Breaking:** model callbacks were replaced by events.
- **Breaking:** requires Ruby >= 3.2 and Active Record >= 7.2; the only runtime dependencies
  are `activerecord` and `activesupport`.
- Locales load from the gem; copying them is optional (`--locales`).
- Actions lock both participants' rows, so concurrent actions on the same pair (double
  submissions, follow vs. block, mutual blocks) can't corrupt data or deadlock.
- The generated associations are read-only; writers such as `following << user` raise.
- Declaring followability on a model that already defines one of its methods raises
  `ConfigurationError` instead of silently replacing it.

### Fixed

- `following?(nil)` and the other predicates return `false` instead of raising (#10).
- STI subclasses can accept requests and appear in followers.
- `myself?`-style identity no longer treats `User#1` and `Company#1` as the same record.
- Duplicate rows are no longer possible.

### Removed

- `myself?`, `follow_requests`, `pending_requests`, `followerable_relationships`,
  `followable_relationships` and `blocks` (see the upgrade guide for their replacements).

## [1.1.2] - 2026-12-21

### Fixed

- The gem failed to load on Rails 8.0+ (`enum` keyword syntax) (#19, #20).
- `unfollow` raised `NameError: uninitialized constant Followability::Followable::Relationship` (#13, #14).
- Accept callbacks received the wrong record; both participants are now passed correctly (#15, #16).
- The README callback examples showed one argument; callbacks are called with `(record, callback_name)` (#17).

### Changed

- The gemspec declares its runtime dependencies (`activerecord`, `activesupport`, `railties` >= 7.0). Rails 6.x is no longer supported.

## [1.1.1] - 2022-10-23

### Added

- `blockers` relation (#12).

### Changed

- Unfollowing callbacks renamed to `unfollowed_by_me` / `unfollowed_by_someone` (#11).

## [1.1.0] - 2022-10-17

### Added

- `unfollow` (#6).

### Changed

- Blocking methods renamed to `block` / `unblock` (#7).

## [1.0.0] - 2022-10-15

### Added

- `decline_follow_request_of`, `remove_follow_request_for`, `send_follow_request_to`,
  `following?`, `mutual_following_with?`, `sent_follow_request_to?`, `block_to`,
  `unblock_to`, `blocked?`, `blocked_by?` and `myself?`.

## [0.1.0] - 2022-10-14

- Initial release.

[Unreleased]: https://github.com/nejdetkadir/followability/compare/v2.0.0...main
[2.0.0]: https://github.com/nejdetkadir/followability/compare/v1.1.2...v2.0.0
[1.1.2]: https://github.com/nejdetkadir/followability/compare/v1.1.1...v1.1.2
[1.1.1]: https://github.com/nejdetkadir/followability/compare/v1.1.0...v1.1.1
[1.1.0]: https://github.com/nejdetkadir/followability/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/nejdetkadir/followability/compare/v0.1.0...v1.0.0
[0.1.0]: https://github.com/nejdetkadir/followability/releases/tag/v0.1.0
