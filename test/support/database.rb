# frozen_string_literal: true

# Connects to SQLite in memory by default. Set DB=postgresql or DB=mysql (and
# optionally DATABASE_URL) to run the suite against another database.
case ENV.fetch('DB', 'sqlite3')
when 'postgresql'
  ActiveRecord::Base.establish_connection(
    ENV.fetch('DATABASE_URL', 'postgres://postgres:postgres@localhost:5432/followability_test')
  )
when 'mysql'
  ActiveRecord::Base.establish_connection(
    ENV.fetch('DATABASE_URL', 'trilogy://root:root@127.0.0.1:3306/followability_test')
  )
else
  ActiveRecord::Base.establish_connection(adapter: 'sqlite3', database: ':memory:')
end

ActiveRecord::Base.logger = Logger.new($stdout) if ENV['SQL_LOG']
ActiveRecord::Schema.verbose = false
