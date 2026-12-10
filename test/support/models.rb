# frozen_string_literal: true

class User < ActiveRecord::Base
  followability can_follow: %w[User Company]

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
  followability friendship: true

  def follow_approval_required?(_follower)
    closed?
  end
end

class Post < ActiveRecord::Base
end

# Lets tests skip the existence check so the unique index decides, as in a real race.
module RaceSimulation
  def relationship(*)
    Thread.current[:followability_race] ? nil : super
  end
end
Followability::Model::Operation.prepend(RaceSimulation)
