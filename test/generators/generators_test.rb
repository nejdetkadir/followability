# frozen_string_literal: true

require 'test_helper'
require 'rails/generators/test_case'
require 'generators/followability/install/install_generator'
require 'generators/followability/upgrade/upgrade_generator'
require 'generators/followability/counter_cache/counter_cache_generator'

module GeneratorTestHelpers
  DESTINATION = File.expand_path('../../tmp/generators', __dir__)

  def self.included(base)
    base.destination DESTINATION
    base.setup :prepare_destination
    base.setup :clean_database
  end

  # Generator tests do not inherit Followability::TestCase, so they clean up themselves.
  def clean_database
    [Followability::Relationship, User, Company, Member, Page, Post].each(&:delete_all)
  end

  # Loads a generated migration and runs it in the given direction.
  def run_migration(path, direction = :up)
    load path
    class_name = File.basename(path, '.rb').sub(/\A\d+_/, '').camelize
    ActiveRecord::Migration.suppress_messages { class_name.constantize.migrate(direction) }
  end

  def recreate_current_schema
    load File.expand_path('../support/schema.rb', __dir__)
    Followability::Relationship.reset_column_information
  end
end

class InstallGeneratorTest < Rails::Generators::TestCase
  include GeneratorTestHelpers

  tests Followability::Generators::InstallGenerator

  teardown { recreate_current_schema }

  def test_creates_a_migration_that_matches_the_model
    run_generator

    assert_migration 'db/migrate/create_followability_relationships.rb' do |content|
      assert_match "ActiveRecord::Migration[#{ActiveRecord::Migration.current_version}]", content
      assert_match 't.integer :kind, null: false', content
      assert_match 'unique: true', content
    end

    ActiveRecord::Base.connection.drop_table(:followability_relationships)
    run_migration(migration_file_name('db/migrate/create_followability_relationships.rb'))
    Followability::Relationship.reset_column_information

    alice = User.create!(name: 'alice')
    bob = User.create!(name: 'bob')

    assert_success alice.follow(bob), :following
  ensure
    Followability::Relationship.delete_all
    User.delete_all
  end

  def test_primary_key_type_option
    run_generator %w[--primary-key-type=uuid]

    assert_migration 'db/migrate/create_followability_relationships.rb' do |content|
      assert_match 'create_table :followability_relationships, id: :uuid', content
      assert_match 'polymorphic: true, null: false, index: false, type: :uuid', content
    end
  end

  def test_locales_are_copied_only_on_request
    run_generator

    assert_no_file 'config/locales/followability.en.yml'

    run_generator %w[--locales]

    assert_file 'config/locales/followability.en.yml', /already_following/
    assert_file 'config/locales/followability.tr.yml', /already_following/
  end

  private

  def assert_success(result, status)
    assert_predicate result, :success?, result.inspect
    assert_equal status, result.status
  end
end

class UpgradeGeneratorTest < Rails::Generators::TestCase
  include GeneratorTestHelpers

  tests Followability::Generators::UpgradeGenerator

  teardown { recreate_current_schema }

  V1_REQUESTED = 0
  V1_BLOCKED = 1
  V1_FOLLOWING = 2

  def setup
    super
    connection = ActiveRecord::Base.connection
    connection.drop_table(:followability_relationships)
    connection.create_table(:followability_relationships) do |t|
      t.references :followerable, polymorphic: true, null: false
      t.references :followable, polymorphic: true, null: false
      t.integer :status
      t.timestamps
    end
    @alice, @bob, @carol, @dave = %w[alice bob carol dave].map { |name| User.create!(name:) }
  end

  def test_converts_1_x_data
    insert(@alice, @bob, V1_FOLLOWING)
    insert(@alice, @carol, V1_REQUESTED)
    insert(@bob, @alice, V1_BLOCKED)
    insert(@carol, @alice, V1_FOLLOWING)

    upgrade!

    refute @alice.following?(@bob), 'follow conflicting with a block is removed'
    assert @alice.follow_requested?(@carol)
    assert @bob.blocking?(@alice)
    assert @carol.following?(@alice)
    assert_equal 3, Followability::Relationship.count
  end

  def test_removes_duplicates_keeping_the_accepted_row
    insert(@alice, @bob, V1_REQUESTED)
    insert(@alice, @bob, V1_FOLLOWING)
    insert(@alice, @bob, V1_FOLLOWING)
    insert(@carol, @dave, V1_REQUESTED)
    insert(@carol, @dave, V1_REQUESTED)

    upgrade!

    assert @alice.following?(@bob)
    assert @carol.follow_requested?(@dave)
    assert_equal 2, Followability::Relationship.count
  end

  def test_duplicates_keep_the_oldest_row_even_with_a_higher_id
    insert(@alice, @bob, V1_REQUESTED, created_at: '2024-01-02 00:00:00')
    insert(@alice, @bob, V1_REQUESTED, created_at: '2024-01-01 00:00:00')

    upgrade!

    assert_equal Time.utc(2024, 1, 1), Followability::Relationship.sole.created_at.utc
  end

  def test_removes_invalid_rows
    insert(@alice, @alice, V1_FOLLOWING)
    insert(@alice, @bob, nil)

    upgrade!

    assert_equal 0, Followability::Relationship.count
  end

  def test_adds_the_unique_index
    upgrade!

    indexes = ActiveRecord::Base.connection.indexes(:followability_relationships)

    assert(indexes.any? { |index| index.unique && index.columns.include?('kind') })
    refute(indexes.any? { |index| index.columns == %w[followerable_type followerable_id] })
  end

  def test_down_restores_the_1_x_shape
    insert(@alice, @bob, V1_FOLLOWING)
    insert(@bob, @carol, V1_BLOCKED)
    path = upgrade!
    @alice.mute(@carol)

    run_migration(path, :down)
    rows = ActiveRecord::Base.connection.select_rows(
      'SELECT followerable_id, followable_id, status FROM followability_relationships ORDER BY followerable_id'
    ).map { |row| row.map(&:to_i) }

    assert_equal [[@alice.id, @bob.id, V1_FOLLOWING], [@bob.id, @carol.id, V1_BLOCKED]], rows
  end

  private

  def insert(actor, target, status, created_at: nil)
    timestamp = created_at ? "'#{created_at}'" : 'CURRENT_TIMESTAMP'
    ActiveRecord::Base.connection.execute(<<~SQL.squish)
      INSERT INTO followability_relationships
        (followerable_type, followerable_id, followable_type, followable_id, status, created_at, updated_at)
      VALUES ('User', #{actor.id}, 'User', #{target.id}, #{status.nil? ? 'NULL' : status},
              #{timestamp}, #{timestamp})
    SQL
  end

  def upgrade!
    run_generator
    path = migration_file_name('db/migrate/upgrade_followability_to_v2.rb')
    run_migration(path)
    Followability::Relationship.reset_column_information
    path
  end
end

# A model whose table name differs from the generator argument's guess.
class Brand < ActiveRecord::Base
  self.table_name = 'companies'
  followability
end

class CounterCacheGeneratorTest < Rails::Generators::TestCase
  include GeneratorTestHelpers

  tests Followability::Generators::CounterCacheGenerator

  teardown { recreate_current_schema }

  def test_adds_and_backfills_the_columns
    alice = Company.create!(name: 'alice')
    bob = Company.create!(name: 'bob')
    alice.follow(bob)

    run_generator %w[Company]

    assert_migration 'db/migrate/add_followability_counters_to_companies.rb',
                     /class AddFollowabilityCountersToCompanies/
    path = migration_file_name('db/migrate/add_followability_counters_to_companies.rb')
    run_migration(path)
    Company.reset_column_information

    assert_equal [0, 1], Company.order(:id).pluck(:followers_count)
    assert_equal [1, 0], Company.order(:id).pluck(:following_count)

    run_migration(path, :down)
    Company.reset_column_information

    refute_includes Company.column_names, 'followers_count'
  ensure
    Company.delete_all
    Followability::Relationship.delete_all
  end

  def test_uses_the_model_table_name
    acme = Brand.create!(name: 'acme')
    globex = Brand.create!(name: 'globex')
    acme.follow(globex)

    run_generator %w[Brand]
    path = migration_file_name('db/migrate/add_followability_counters_to_brands.rb')
    run_migration(path)
    Brand.reset_column_information

    assert_equal [1, 0], Brand.order(:id).pluck(:following_count)

    run_migration(path, :down)
    Brand.reset_column_information
  end
end
