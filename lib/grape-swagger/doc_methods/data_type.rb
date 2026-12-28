# frozen_string_literal: true

module GrapeSwagger
  module DocMethods
    class DataType
      class << self
        def call(value)
          raw_data_type = value.is_a?(Hash) ? value[:type] : value
          raw_data_type ||= 'String'
          raw_data_type = parse_multi_type(raw_data_type)

          case raw_data_type.to_s
          when 'Boolean', 'Date', 'Integer', 'String', 'Float', 'Array'
            raw_data_type.to_s.downcase
          when 'Hash', 'JSON'
            'object'
          when 'Rack::Multipart::UploadedFile', 'File'
            'file'
          when 'Grape::API::Boolean'
            'boolean'
          when 'BigDecimal'
            'double'
          when 'DateTime', 'Time'
            'dateTime'
          when 'Numeric'
            'long'
          when 'Symbol'
            'string'
          else
            parse_entity_name(raw_data_type)
          end
        end

        def parse_multi_type(raw_data_type)
          case raw_data_type
          when /\A\[.*\]\z/
            type_as_string = raw_data_type.gsub(/[\[\s+\]]/, '').split(',').first
            begin
              Object.const_get(type_as_string)
            rescue NameError
              type_as_string
            end
          when Array
            raw_data_type.first
          else
            raw_data_type
          end
        end

        def parse_entity_name(model)
          generator = GrapeSwagger.schema_name_generator
          model = model.safe_constantize || model if generator && model.is_a?(String) && model.match?(/\A(?:::)?[A-Z]/)
          return model.entity_name if model.respond_to?(:entity_name)
          return default_entity_name(model) unless generator && registered_model?(model)

          name = generator.call(model)
          return name if name.is_a?(String) && name.present?

          raise ArgumentError, "schema_name_generator for #{model} must return a nonblank String, got #{name.inspect}"
        end

        def default_entity_name(model)
          name = model.to_s
          if name.end_with?('::Entity', '::Entities')
            name.split('::')[0..-2].join('_')
          elsif name.start_with?('Entity::', 'Entities::', 'Representable::')
            name.split('::')[1..-1].join('_')
          else
            name.split('::').join('_')
          end
        end

        def request_primitive?(type)
          request_primitives.include?(type.to_s.downcase)
        end

        def primitive?(type)
          primitives.include?(type.to_s.downcase)
        end

        def json?(raw_data_type)
          parse_multi_type(raw_data_type).to_s == 'JSON'
        end

        # 'json' stays so that `documentation: { type: JSON }` counts as a request type,
        # although `call` maps it to 'object'.
        def request_primitives
          primitives + %w[object string boolean file json array]
        end

        def primitives
          PRIMITIVE_MAPPINGS.keys.map(&:downcase)
        end

        def query_array_primitive?(type)
          query_array_primitives.include?(type.to_s.downcase)
        end

        def query_array_primitives
          primitives << 'string'
        end

        def mapping(value)
          PRIMITIVE_MAPPINGS[value] || 'string'
        end

        def collections
          %w[csv ssv tsv pipes multi brackets]
        end

        private

        def registered_model?(model)
          model.is_a?(Class) && GrapeSwagger.model_parsers.find(model)
        end
      end

      PRIMITIVE_MAPPINGS = {
        'integer' => %w[integer int32],
        'long' => %w[integer int64],
        'float' => %w[number float],
        'double' => %w[number double],
        'byte' => %w[string byte],
        'date' => %w[string date],
        'dateTime' => %w[string date-time],
        'binary' => %w[string binary],
        'password' => %w[string password],
        'email' => %w[string email],
        'uuid' => %w[string uuid]
      }.freeze
    end
  end
end
