## [1.1.2] - 2026-12-11
- Fixed: the gem failed to load on Rails 8.0+ (`enum` keyword syntax) (#19, #20)
- Fixed: `unfollow` raised `NameError: uninitialized constant Followability::Followable::Relationship` (#13, #14)
- Fixed: accept callbacks received the wrong record; both participants are now passed correctly (#15, #16)
- Fixed: README callback examples showed one argument; callbacks are called with `(record, callback_name)` (#17)
- Changed: the gemspec now declares its runtime dependencies (`activerecord`, `activesupport`, `railties` >= 7.0); Rails 6.x is no longer supported

## [1.1.1] - 2022-10-23
- Added `blockers` relation (#12)
- Renamed unfollowing callback methods to `unfollowed_by_me` / `unfollowed_by_someone` (#11)

## [1.1.0] - 2022-10-17
- Added `unfollow` (#6)
- Renamed blocking methods to `block` / `unblock` (#7)

## [1.0.0] - 2022-10-15
- Added belowing methods
  - decline_follow_request_of
  - remove_follow_request_for
  - send_follow_request_to
  - following?
  - mutual_following_with?
  - sent_follow_request_to?
  - block_to
  - unblock_to
  - blocked?
  - blocked_by?
  - myself?

## [0.1.0] - 2022-10-14

- Initial release
