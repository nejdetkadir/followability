# Public and private accounts (Instagram-style)

Public accounts are followed directly, and private accounts approve follows.

```ruby
# migration
add_column :users, :private_account, :boolean, null: false, default: false

class User < ApplicationRecord
  followability

  def follow_approval_required?(follower)
    private_account?
  end
end
```

```ruby
result = alice.follow(bob)
result.status # => :following (bob is public) or :requested (bob is private)
```

## The request inbox

```ruby
bob.incoming_follow_requests              # users waiting for approval
bob.accept_follow_request(alice)          # => status :accepted
bob.decline_follow_request(alice)         # => status :declined
alice.outgoing_follow_requests            # requests alice sent
alice.cancel_follow_request(bob)          # => status :cancelled
alice.follow_requested?(bob)              # pending?
```

To show when each request arrived, read the rows:

```ruby
bob.incoming_followability_relationships.follow.requested
   .includes(:followerable).order(created_at: :desc)
   .each { |r| puts "#{r.actor.name} asked #{time_ago_in_words(r.created_at)} ago" }
```

## A follow button with three states

```erb
<% if current_user.following?(user) %>
  <%= button_to "Unfollow", follow_path(user), method: :delete %>
<% elsif current_user.follow_requested?(user) %>
  <%= button_to "Requested", follow_path(user), method: :delete %>  <%# unfollow withdraws the request %>
<% else %>
  <%= button_to "Follow", follows_path(user_id: user.id) %>
<% end %>
```

`unfollow` removes either an accepted follow or a pending request, so one `destroy` action
covers both states.

## Switching an account to public

Existing requests stay pending after an account becomes public. To accept them all:

```ruby
bob.incoming_follow_requests.find_each { |follower| bob.accept_follow_request(follower) }
```

## Exceptions to the rule

The hook receives the follower, so it can make exceptions:

```ruby
def follow_approval_required?(follower)
  private_account? && !follower.staff?
end
```
