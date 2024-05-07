import Config

config :plug, validate_header_keys_during_test: false

config :logger, :default_formatter,
  format: "$metadata[$level] $message\n",
  metadata: :all,
  colors: [enabled: false],
  utc_log: true
