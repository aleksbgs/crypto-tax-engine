Rails.application.configure do
  config.eager_load = true
  config.log_level = :info
  config.log_tags = [:request_id]
  config.assume_ssl = true
  config.force_ssl = true
end
