# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path('../lib', __dir__)
require 'followability'

require 'minitest/autorun'
require_relative 'support/database'

ActiveRecord::Schema.define do
  create_table :users, force: true do |t|
    t.string :name
  end

  create_table :followability_relationships, force: true do |t|
    t.references :followerable, polymorphic: true, null: false
    t.references :followable, polymorphic: true, null: false
    t.integer :status
    t.timestamps
  end
end

class User < ActiveRecord::Base
  followability

  attr_reader :callback_calls

  def follow_request_accepted_by_me(record, callback_name)
    (@callback_calls ||= []) << [callback_name, record]
  end

  def follow_request_accepted_by_someone(record, callback_name)
    (@callback_calls ||= []) << [callback_name, record]
  end
end
