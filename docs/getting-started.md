# Getting started

## 1. Install

```bash
bundle add followability
bin/rails generate followability:install
bin/rails db:migrate
```

The generator creates one table, `followability_relationships`. It reads
`config.generators` for UUID primary keys; pass `--primary-key-type=uuid` to override that.
Translations load from the gem automatically. Run the generator with `--locales` only if you
want to edit the messages.

## 2. Declare a model

```ruby
class User < ApplicationRecord
  followability
end
```

Declare it on the base class. STI subclasses such as `Admin < User` inherit it.

## 3. Follow

```ruby
alice.follow(bob).status   # => :following
alice.following?(bob)      # => true
bob.followers.to_a         # => [alice]
alice.unfollow(bob)
```

## 4. Private accounts (optional)

```ruby
class User < ApplicationRecord
  followability

  def follow_approval_required?(follower)
    private_account?
  end
end

alice.follow(bob).status         # => :requested
bob.incoming_follow_requests     # => [alice]
bob.accept_follow_request(alice) # or decline_follow_request(alice)
```

## 5. Handle results

Actions never raise for expected situations. They return a `Followability::Result`:

```ruby
result = alice.follow(bob)
if result.success?
  # result.status: :following or :requested
else
  # result.error: :blocked_by, :already_following, ...
  # result.message: translated text for the user
end
```

To raise instead, use the bang variant: `alice.follow!(bob)`.

## Next steps

- [Concepts](concepts.md): the data model, results and errors.
- [API reference](api.md).
- Recipes in [guides/](guides/).
