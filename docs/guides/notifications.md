# Notifications and Turbo Streams

Followability publishes an `ActiveSupport::Notifications` event after every successful
action, once all surrounding transactions have committed. Nothing is published for failed
actions or rolled-back transactions, so jobs never see data that doesn't exist.

## With noticed

```ruby
# config/initializers/followability.rb
Rails.application.config.after_initialize do
  Followability.subscribe(:follow_requested) do |event|
    FollowRequestNotifier.with(record: event.payload[:relationship])
                         .deliver(event.payload[:target])
  end

  Followability.subscribe(:follow) do |event|
    NewFollowerNotifier.with(follower: event.payload[:actor]).deliver(event.payload[:target])
  end

  Followability.subscribe(:follow_request_accepted) do |event|
    # actor accepted; target is the follower who asked
    RequestAcceptedNotifier.with(by: event.payload[:actor]).deliver(event.payload[:target])
  end
end
```

Subscribers run synchronously in the request. Keep them small: deliver later, enqueue a job,
or broadcast later.

## With Turbo Streams

```ruby
Followability.subscribe(:follow) do |event|
  target = event.payload[:target]
  Turbo::StreamsChannel.broadcast_replace_later_to(
    target, :followers,
    target: "followers_count_#{target.id}",
    partial: "users/followers_count", locals: { user: target }
  )
end
```

## Payloads

| key | value |
|---|---|
| `actor` | the record that performed the action |
| `target` | the record it was performed on |
| `relationship` | the `Followability::Relationship` row; for destroy events, the deleted (frozen) row |

Events: `follow`, `follow_requested`, `follow_request_accepted`, `follow_request_declined`,
`follow_request_cancelled`, `unfollow`, `follower_removed`, `block`, `unblock`, `mute`,
`unmute`.

`unfollow` on a pending request publishes `follow_request_cancelled`, not `unfollow`.

## One subscriber for everything

```ruby
Followability.subscribe do |event|
  ActivityLog.create!(name: event.name, actor: event.payload[:actor], target: event.payload[:target])
end
```
