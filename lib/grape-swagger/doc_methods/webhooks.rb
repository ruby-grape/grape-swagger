# frozen_string_literal: true

module GrapeSwagger
  module DocMethods
    # Adds webhooks from configuration to an OpenAPI 3.1 document.
    #
    # The configuration is already shaped like an OpenAPI Path Item Object, so it is passed through
    # with its keys symbolized (definitions loaded from YAML or JSON arrive as strings). The exporter
    # rewrites Swagger 2.0 style `#/definitions/` references when it writes the webhook.
    module Webhooks
      class << self
        def apply(spec, webhooks_config)
          return unless webhooks_config

          raise ArgumentError, 'webhooks must be a Hash of name => Path Item' unless webhooks_config.is_a?(Hash)

          webhooks_config.each do |name, webhook_def|
            raise ArgumentError, "webhook #{name} must be a Hash (a Path Item Object)" unless webhook_def.is_a?(Hash)

            # The path item's fields are kept as extensions and exported through the exporter.
            path_item = GrapeSwagger::OpenAPI::PathItem.new(extensions: webhook_def.deep_symbolize_keys)
            spec.add_webhook(name.to_s, path_item)
          end
        end
      end
    end
  end
end
