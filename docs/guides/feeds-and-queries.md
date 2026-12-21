# Feeds, suggestions and avoiding N+1

## A home feed

```ruby
authors = User.followed_by(current_user).not_muted_by(current_user)
Post.where(user: authors).or(Post.where(user: current_user)).order(created_at: :desc)
```

`followed_by` is a subquery, so the feed is one SQL query no matter how many people the user
follows.

## Who to follow

```ruby
User.where.not(id: current_user)
    .where.not(id: current_user.following_ids)
    .not_blocked_by(current_user)
    .not_blocking(current_user)
    .limit(5)
```

Friends of friends:

```ruby
User.where(id: Followability::Relationship.follow.accepted
                 .where(followerable_type: "User", followerable_id: current_user.following_ids)
                 .select(:followable_id))
    .where.not(id: [current_user.id, *current_user.following_ids])
```

## Follow buttons in a list without N+1

Each predicate runs one query. In a list, load the ids once instead:

```ruby
# controller
@users = User.page(params[:page])
@following_ids = current_user.following_ids.to_set
@requested_ids = current_user.outgoing_follow_requests.ids.to_set
```

```erb
<% @users.each do |user| %>
  <% if @following_ids.include?(user.id) %> ... <% end %>
<% end %>
```

## Preloading

`followers`, `following`, `incoming_follow_requests`, `outgoing_follow_requests`,
`blocking`, `blockers` and `muting` are associations, so they preload:

```ruby
User.includes(:followers).each { |user| user.followers.size } # a fixed number of queries, not one per user
```

For counts in lists, prefer [counter caches](counter-caches.md).

## Pagination

Every list and scope is an `ActiveRecord::Relation`, so pagination gems work:
`current_user.followers.page(2)`, `pagy(User.followers_of(bob))`.
