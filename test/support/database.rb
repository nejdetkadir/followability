# frozen_string_literal: true

# Connects to SQLite in memory by default. Set DB=postgresql (and optionally
# DATABASE_URL) to run the suite against PostgreSQL.
case ENV.fetch('DB', 'sqlite3')
when 'postgresql'
  ActiveRecord::Base.establish_connection(
    ENV.fetch('DATABASE_URL', 'postgres://postgres:postgres@localhost:5432/followability_test')
  )
else
  ActiveRecord::Base.establish_connection(adapter: 'sqlite3', database: ':memory:')
end

ActiveRecord::Base.logger = Logger.new($stdout) if ENV['SQL_LOG']
ActiveRecord::Schema.verbose = false
