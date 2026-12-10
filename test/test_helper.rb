# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path('../lib', __dir__)
require 'followability'

require 'minitest/autorun'

ActiveRecord::Base.establish_connection(adapter: 'sqlite3', database: ':memory:')
ActiveRecord::Schema.verbose = false
ActiveRecord::Schema.define do
  create_table :users do |t|
    t.string :name
  end

  create_table :followability_relationships do |t|
    t.references :followerable, polymorphic: true, null: false
    t.references :followable, polymorphic: true, null: false
    t.integer :status
    t.timestamps
  end
end

I18n.load_path << File.expand_path('../config/locales/en.yml', __dir__)
I18n.backend.reload!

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
