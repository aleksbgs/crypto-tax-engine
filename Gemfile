source "https://rubygems.org"

ruby "3.2.2"

gem "rails", "~> 7.1"
gem "pg", "~> 1.5"
gem "puma", "~> 6.0"
gem "sidekiq", "~> 7.0"
gem "redis", "~> 5.0"
gem "bigdecimal", "~> 3.1"
gem "activerecord-import", "~> 1.5"

group :development, :test do
  gem "rspec-rails", "~> 6.1"
  gem "factory_bot_rails", "~> 6.4"
  gem "faker", "~> 3.2"
  gem "pry-rails"
  gem "database_cleaner-active_record"
end

group :test do
  gem "shoulda-matchers", "~> 5.3"
  gem "timecop", "~> 0.9"
end
