# frozen_string_literal: true

module GrapeSwagger
  module Exporter
    # Base exporter class for converting OpenAPI::Document to output format.
    class Base
      attr_reader :spec

      def initialize(spec)
        @spec = spec
      end

      def export
        raise NotImplementedError, 'Subclasses must implement #export'
      end

      # Hash keys whose empty hash is data: an OAuth2 flow's `scopes` is required even when empty,
      # and `default: {}` is a legitimate default value.
      KEEP_EMPTY_HASH_KEYS = %w[scopes default].freeze

      # Keys whose values are user data (examples, defaults, vendor extensions). Their contents are copied
      # as given, so a nil inside an example stays in the example.
      USER_DATA_KEYS = %w[example examples default enum const].freeze

      # Keys whose value maps names to schemas or responses. The names are data, so a property or a
      # response code called `default` is still that entry, and only its value is examined.
      SCHEMA_MAP_KEYS = %w[properties patternProperties definitions $defs dependentSchemas
                           responses schemas headers parameters requestBodies securitySchemes
                           links callbacks].freeze

      protected

      def user_data_key?(key)
        name = key.to_s
        USER_DATA_KEYS.include?(name) || name.start_with?('x-')
      end

      # Rewrites every Swagger 2.0 `#/definitions/` reference, at any depth, to `#/components/schemas/`.
      # User data is left alone.
      def rewrite_definition_refs(node)
        case node
        when Hash
          node.each_with_object({}) do |(k, v), result|
            result[k] =
              if user_data_key?(k) then v
              elsif k.to_s == '$ref' && v.is_a?(String)
                v.gsub('#/definitions/', '#/components/schemas/')
              elsif SCHEMA_MAP_KEYS.include?(k.to_s) && v.is_a?(Hash)
                v.transform_values { |schema| rewrite_definition_refs(schema) }
              elsif k.to_s == 'mapping' && v.is_a?(Hash)
                v.transform_values { |target| rewrite_definition_target(target) }
              else rewrite_definition_refs(v)
              end
          end
        when Array
          node.map { |v| rewrite_definition_refs(v) }
        else
          node
        end
      end

      def rewrite_definition_target(target)
        target.is_a?(String) ? target.gsub('#/definitions/', '#/components/schemas/') : target
      end

      # Compacts each schema of a name-to-schema map; the names themselves are kept as they are.
      def compact_schema_map(map)
        map.each_with_object({}) do |(name, schema), memo|
          memo[name] = compact_hash(schema, preserve_empty_arrays: true) unless schema.nil?
        end
      end

      # Remove nil values and empty hashes, but preserve intentionally empty arrays like
      # security: [] and the empty hashes named in KEEP_EMPTY_HASH_KEYS.
      def compact_hash(hash, preserve_empty_arrays: false)
        case hash
        when Hash
          hash.each_with_object({}) do |(k, v), result|
            if user_data_key?(k)
              result[k] = v unless v.nil?
            elsif SCHEMA_MAP_KEYS.include?(k.to_s) && v.is_a?(Hash)
              schemas = compact_schema_map(v)
              result[k] = schemas unless blank?(schemas)
            # Preserve empty arrays in certain contexts (e.g., security scopes)
            elsif v.is_a?(Array) && v.empty? && preserve_empty_arrays
              result[k] = v
            else
              compacted = compact_hash(v, preserve_empty_arrays: true)
              keep_empty = compacted == {} && KEEP_EMPTY_HASH_KEYS.include?(k.to_s)
              result[k] = compacted if keep_empty || !blank?(compacted)
            end
          end
        when Array
          # Keep array members as they are: empty hashes (security: [{api_key: []}]) and nils
          # (a nullable enum's null member) are data.
          hash.map { |v| compact_hash(v, preserve_empty_arrays: preserve_empty_arrays) }
        else
          hash
        end
      end

      def blank?(value)
        return true if value.nil?
        # Only consider empty if it's an empty hash (not array - arrays can be intentionally empty)
        return true if value.is_a?(Hash) && value.empty?

        false
      end
    end
  end
end
