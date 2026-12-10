# frozen_string_literal: true

class User < ActiveRecord::Base
  followability can_follow: %w[User Company], counter_cache: true

  def follow_approval_required?(_follower)
    private_account?
  end
end

class Admin < User
end

class Company < ActiveRecord::Base
  followability
end

class Member < ActiveRecord::Base
  followability friendship: true, counter_cache: true

  def follow_approval_required?(_follower)
    closed?
  end
end

class Post < ActiveRecord::Base
end

# Declares counter_cache without the columns, to test the error message.
class Page < ActiveRecord::Base
  followability counter_cache: true
end

# Lets tests skip the existence check so the unique index decides, as in a real race.
module RaceSimulation
  def relationship(*)
    Thread.current[:followability_race] ? nil : super
  end
end
Followability::Model::Operation.prepend(RaceSimulation)
