# Controllers and JSON APIs

## HTML

```ruby
class FollowsController < ApplicationController
  before_action :set_user

  def create
    respond_with_result current_user.follow(@user)
  end

  def destroy
    respond_with_result current_user.unfollow(@user)
  end

  private

  def set_user
    @user = User.find(params[:user_id])
  end

  def respond_with_result(result)
    flash = result.success? ? { notice: t(".#{result.status}") } : { alert: result.message }
    redirect_back fallback_location: user_path(@user), **flash
  end
end
```

## JSON

```ruby
def create
  result = current_user.follow(User.find(params[:user_id]))

  if result.success?
    render json: { status: result.status }, status: :created
  else
    render json: { error: result.error, message: result.message }, status: error_status(result.error)
  end
end

private

def error_status(error)
  case error
  when :invalid_target, :not_followable, :self then :unprocessable_entity
  when :blocked, :blocked_by then :forbidden
  when :already_following, :already_requested then :conflict
  else :unprocessable_entity
  end
end
```

`result.error` is a stable symbol that API clients can branch on, and `result.message` is
translated for the current `I18n.locale`.

## Raising instead

When a failure is unexpected, a bang method plus `rescue_from` keeps actions short:

```ruby
class ApplicationController < ActionController::Base
  rescue_from Followability::ActionError do |error|
    redirect_back fallback_location: root_path, alert: error.message
  end
end

def create
  current_user.follow!(User.find(params[:user_id]))
  redirect_back fallback_location: root_path
end
```

## Request inbox

```ruby
class FollowRequestsController < ApplicationController
  def index
    @requests = current_user.incoming_followability_relationships.follow.requested
                            .includes(:followerable).order(created_at: :desc)
  end

  def update # accept
    follower = User.find(params[:id])
    result = current_user.accept_follow_request(follower)
    redirect_to follow_requests_path, **(result.success? ? {} : { alert: result.message })
  end

  def destroy # decline
    current_user.decline_follow_request(User.find(params[:id]))
    redirect_to follow_requests_path
  end
end
```
