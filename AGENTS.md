# AGENTS.md

Instructions for AI coding agents (and humans) working **on this gem**. If you are using the
gem in an app, read [llms.txt](llms.txt) instead.

## What this is

`followability` adds follows, follow requests, blocks and mutes to Active Record models.
The 2.x design, its decisions and the evidence behind them are in
[docs/design/2.0.md](docs/design/2.0.md). Read it before changing behaviour.

## Commands

```bash
bin/setup                                   # bundle install
bundle exec rake                            # tests + rubocop (must pass before every commit)
bundle exec rake test                       # tests only (SQLite in memory)
DB=postgresql DATABASE_URL=postgres://... bundle exec rake test
DB=mysql DATABASE_URL=trilogy://...       bundle exec rake test
RAILS_VERSION="~> 7.2.0" bundle update && bundle exec rake test   # other Rails versions
bundle exec rake docs:llms                  # regenerate llms-full.txt after editing docs
bundle exec rake test TEST=test/docs_test.rb # RBS parses, llms-full.txt is fresh, links resolve
bundle exec yard stats --list-undoc         # check API docs coverage
```

`Gemfile.lock` is not committed: each Ruby/Rails/DB combination in CI resolves its own.

## Map

| path | role |
|---|---|
| `lib/followability.rb` | entry point; loads modules, locales, the Railtie; extends `ActiveRecord::Base` with the macro |
| `lib/followability/model.rb` | `followability` macro, setup, shared helpers (`record?`, `same_record?`, `exists?`, `records`) |
| `lib/followability/model/config.rb` | declared options (`can_follow`, `friendship`, `counter_cache`) |
| `lib/followability/model/associations.rb` | scoped relationship associations and the `has_many :through` readers |
| `lib/followability/model/readers.rb` | type-argument versions of the readers, `friends` |
| `lib/followability/model/predicates.rb` | nil-safe predicates |
| `lib/followability/model/actions.rb` | the ten actions and their bang variants |
| `lib/followability/model/operation.rb` | runs an action: preconditions, transaction, race handling, event |
| `lib/followability/model/scopes.rb` | class scopes (`followed_by`, `not_blocked_by`, ...) |
| `lib/followability/model/counter_cache.rb` | counter updates and recount |
| `lib/followability/relationship.rb` | the `Followability::Relationship` model |
| `lib/followability/result.rb`, `errors.rb`, `events.rb` | public result, error classes, notifications |
| `lib/generators/followability/` | install, upgrade (1.x → 2.0 data migration) and counter_cache generators |
| `config/locales/` | `en` and `tr` messages under `followability.errors.<code>` |
| `sig/followability.rbs` | public type signatures |
| `test/` | Minitest suites; `test/support/` holds the DB connection, schema and models |

## Invariants (never break these)

1. One row per (actor, target, kind), enforced by the unique index. `requested` exists only
   for `follow`.
2. A block deletes follows and requests in both directions, in the same transaction.
3. Every action goes through `Operation#call`. It opens `transaction(requires_new: true)` on
   every connection pool involved, locks both participants' rows in a fixed order (this
   serializes actions on a pair and prevents deadlocks), turns `RecordNotUnique` into an
   `:already_*` result and publishes the event after all transactions commit, outside the
   `rescue`. Failures publish nothing.
4. Actions return `Result`; only bang methods raise. Predicates never raise.
5. Type columns hold `polymorphic_name` (the STI base class). Never compare with
   `record.class.name`; use `Model.same_record?` / `Model.same_type?` or let Active Record
   build the polymorphic condition (`where(followerable: record)`).
6. Accepted follows change only through `Relationship` callbacks (create/update/destroy) so
   counter caches stay right. Don't use `delete_all` / `update_all` on follow rows in
   library code. The generated associations are read-only (`Associations::ReadOnly`).
7. `Model.setup` refuses to replace methods the model already defines. Add any new public
   method name to the modules it checks.

## Adding or changing an action

1. Add it to `Actions::ACTIONS` and implement it with `followability_operation`.
2. Add any new error code to `Result::ERROR_CLASSES` and to **every** file in
   `config/locales/`. A test checks every locale.
3. Add any new event to `Followability::EVENTS`.
4. Add tests for success, every failure code, the event, and the counter cache if follows
   change.
5. Update `sig/followability.rbs`, `docs/api.md`, the relevant guide, `CHANGELOG.md`, and
   run `rake docs:llms`.

## Conventions

- Ruby 3.2 syntax, single quotes, 120 columns; RuboCop config in `.rubocop.yml`.
- Public methods have YARD comments; internal ones are marked `@api private`.
- Concurrency tests (`test/followability/concurrency_test.rb`) run only on PostgreSQL and
  MySQL; run them locally with Docker before touching `Operation`.
- Tests: one file per area under `test/followability/`. Use `Followability::TestCase`
  helpers (`user`, `assert_success`, `assert_failure`, `capture_events`). Generator tests run
  the generated migrations against the database.
- No new runtime dependencies beyond `activerecord` and `activesupport`.
- Keep changes scoped; open an issue before large redesigns.

## Don't

- Don't commit `Gemfile.lock`, edit `llms-full.txt` by hand, or skip `bundle exec rake`.
- Don't bump the version, tag, or publish to RubyGems. Releases are done by the maintainer.
