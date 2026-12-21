# Contributing

Thanks for helping! Bug reports, docs fixes and pull requests are welcome.

## Before you start

- **Bugs:** open an issue with a minimal reproduction (the bug template has a single-file
  script you can fill in).
- **Features:** open an issue first so we can agree on the API. The scope and the reasoning
  behind the current design are in [docs/design/2.0.md](docs/design/2.0.md).

## Setup

```bash
git clone https://github.com/nejdetkadir/followability.git
cd followability
bin/setup
bundle exec rake        # tests + rubocop
```

To test other databases or Rails versions, see the commands in [AGENTS.md](AGENTS.md#commands).

## Pull requests

- Branch from `next` while 2.x is in development; otherwise from `main`.
- Add tests for every behaviour change; CI runs Ruby 3.2–4.0 × Rails 7.2–8.1 on SQLite,
  PostgreSQL and MySQL.
- Update `docs/`, `sig/followability.rbs` and `CHANGELOG.md` (under "Unreleased"), then run
  `bundle exec rake docs:llms`.
- Keep pull requests focused; one change per PR.

AI-assisted contributions are welcome. Please review the output yourself and make sure the
agent followed [AGENTS.md](AGENTS.md).

## Code of conduct

This project follows the [code of conduct](CODE_OF_CONDUCT.md).

## Releasing (maintainer only)

1. In a pull request, set `lib/followability/version.rb` and move "Unreleased" in
   `CHANGELOG.md` under the new version and date.
2. After it is merged and CI is green on `main`, tag that commit and push the tag:
   `git tag v2.0.0 && git push origin v2.0.0`.
3. The `release` workflow publishes the gem through RubyGems trusted publishing. The tag must
   match `VERSION`, or the workflow fails without publishing.
