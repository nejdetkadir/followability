# frozen_string_literal: true

ActiveRecord::Schema.define do
  create_table :users, force: true do |t|
    t.string :type
    t.string :name
    t.boolean :private_account, null: false, default: false
    t.integer :followers_count, null: false, default: 0
    t.integer :following_count, null: false, default: 0
  end

  create_table :companies, force: true do |t|
    t.string :name
  end

  create_table :members, force: true do |t|
    t.string :name
    t.boolean :closed, null: false, default: false
    t.integer :followers_count, null: false, default: 0
    t.integer :following_count, null: false, default: 0
  end

  create_table :pages, force: true do |t|
    t.string :name
  end

  create_table :posts, force: true do |t|
    t.string :title
  end

  create_table :followability_relationships, force: true do |t|
    t.references :followerable, polymorphic: true, null: false
    t.references :followable, polymorphic: true, null: false
    t.integer :kind, null: false
    t.integer :status, null: false, default: 1
    t.timestamps
  end

  add_index :followability_relationships,
            %i[followerable_type followerable_id followable_type followable_id kind],
            unique: true, name: 'index_followability_relationships_uniqueness'
  add_index :followability_relationships,
            %i[followable_type followable_id kind status],
            name: 'index_followability_relationships_on_target'
end
