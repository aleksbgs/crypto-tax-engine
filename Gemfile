source "https://rubygems.org"

ruby "~> 3.3"

gem "rails", "~> 8.0"
gem "pg", "~> 1.5"
gem "puma", "~> 6.0"
gem "sidekiq", "~> 7.0"
gem "redis", "~> 5.0"
gem "bigdecimal", "~> 3.1"
gem "activerecord-import", "~> 1.5"

group :development do
  gem "pry-rails"
  gem "rubocop", "~> 1.60"
  gem "rubocop-rails", "~> 2.24"
  gem "rubocop-rspec", "~> 2.26"
end

group :development, :test do
  gem "rspec-rails", "~> 7.0"
  gem "factory_bot_rails", "~> 6.4"
  gem "faker", "~> 3.2"
  gem "database_cleaner-active_record"
end

group :test do
  gem "shoulda-matchers", "~> 6.0"
  gem "timecop", "~> 0.9"
  gem "simplecov", "~> 0.22", require: false
end
