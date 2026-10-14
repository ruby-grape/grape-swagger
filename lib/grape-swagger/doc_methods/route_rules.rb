# frozen_string_literal: true

module GrapeSwagger
  module DocMethods
    # Pure per-route decisions used by the Swagger 2.0 generator (Endpoint), kept apart from it so they
    # can be reasoned about without building a whole document.
    module RouteRules
      SUPPORTS_CONSUMES = %i[post put patch].freeze

      class << self
        # `token_owner` is a lambda that resolves the token owner on first use, or nil when
        # `token_owner:` is not configured. Hidden procs are only evaluated when they are reached.
        def hidden_route?(route, token_owner)
          route_hidden = route.settings.try(:[], :swagger).try(:[], :hidden)
          hidden_val = route.hidden
          route_hidden = hidden_val unless hidden_val.nil?
          evaluate_hidden(route_hidden, token_owner)
        end

        def hidden_parameter?(value, token_owner)
          return false if value[:required]

          evaluate_hidden(value.dig(:documentation, :hidden), token_owner)
        end

        def evaluate_hidden(hidden, token_owner)
          return hidden unless hidden.is_a?(Proc)
          return hidden.call unless token_owner

          GrapeSwagger::TokenOwnerResolver.evaluate_proc(hidden, token_owner.call)
        end

        def file_response?(value)
          value.to_s.casecmp('file').zero?
        end

        def produces(route, format)
          produces = route.produces
          return ['application/octet-stream'] if file_response?(route.success) && !produces.present?

          route_mime_types = ProducesConsumes.call(produces) if produces.present?
          route_mime_types.presence || ProducesConsumes.call(format)
        end

        def consumes(route, format)
          return unless SUPPORTS_CONSUMES.include?(route.request_method.downcase.to_sym)

          ProducesConsumes.call(route.settings.dig(:description, :consumes) || format)
        end

        # Explicit route tags win; otherwise the first path segment that is not a prefix or version.
        def tag_names(route, path)
          route.tags.presence || derived_tags(route, path)
        end

        # The first path segment that is not a prefix or version.
        def derived_tags(route, path)
          version = Array(Version.get(route)).map(&:to_s)
          prefix = route.prefix.to_s.split('/').reject(&:empty?)
          Array(
            path.split('{')[0].split('/').reject(&:empty?).delete_if do |i|
              prefix.include?(i) || version.include?(i)
            end.first
          ).presence
        end

        # User-supplied tags replace derived tags of the same name and follow them.
        def merge_tags(derived_tags, user_tags)
          return derived_tags unless user_tags

          names = user_tags.map { |t| t[:name] }
          derived_tags.reject { |t| names.include?(t[:name]) } + user_tags
        end

        # The `default` response entry from `default_response:`, or nil.
        # `route.default` is OrderedOptions / Hash#default, not the desc key. Grape < 4 keeps
        # `desc ..., default:` under settings[:description][:default] instead of remapping it to
        # `default_response`; drop this fallback with `default:` in grape-swagger 3.0.
        def default_response_code(route)
          entity = route.default_response || route.settings.dig(:description, :default)
          return if entity.nil?

          code = { code: 'default', message: 'Default Response' }
          if entity.is_a?(Hash)
            code[:message] = entity[:message] || code[:message]
            code[:model] = entity[:model] if entity[:model].present?
          else
            code[:model] = entity
          end
          code
        end
      end
    end
  end
end
