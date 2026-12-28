# frozen_string_literal: true

module GrapeSwagger
  module DocMethods
    class ParseParams
      class << self
        def call(param, settings, path, route, definitions, consumes) # rubocop:disable Metrics/ParameterLists
          method = route.request_method
          additional_documentation = settings.fetch(:documentation, {})
          settings.merge!(additional_documentation)
          data_type = DataType.call(settings)

          value_type = settings.merge(data_type: data_type, path: path, param_name: param, method: method)

          # required properties
          @parsed_param = {
            in: param_type(value_type, consumes),
            name: settings[:full_name] || param
          }
          fix_name_of_body_array_param(value_type)

          # optional properties
          document_description(settings)
          document_type_and_format(settings, data_type)
          document_json_outside_body(settings, value_type)
          document_array_param(value_type, definitions) if value_type[:is_array]
          document_default_value(settings) unless value_type[:is_array]
          document_range_values(settings) unless value_type[:is_array]
          document_required(settings)
          document_length_limits(value_type)
          document_pattern(settings)
          document_additional_properties(definitions, settings) unless value_type[:is_array]
          document_add_extensions(settings)
          document_example(settings)

          @parsed_param
        end

        private

        def fix_name_of_body_array_param(value_type)
          return unless @parsed_param[:in] == 'body' && value_type[:is_array]

          @parsed_param[:name] = @parsed_param[:name].delete_suffix('[]')
        end

        def document_description(settings)
          description = settings[:desc] || settings[:description]
          @parsed_param[:description] = description if description
        end

        def document_required(settings)
          @parsed_param[:required] = settings[:required] || false
          @parsed_param[:required] = true if @parsed_param[:in] == 'path'
        end

        def document_range_values(settings)
          values               = settings[:values] || nil
          enum_or_range_values = parse_enum_or_range_values(values)
          @parsed_param.merge!(enum_or_range_values) if enum_or_range_values
        end

        def document_default_value(settings)
          return unless settings.key?(:default)

          default = settings[:default]
          default = default.to_json if @parsed_param[:json_scalar] && !default.is_a?(String)
          @parsed_param[:default] = default
        end

        def document_type_and_format(settings, data_type)
          if DataType.primitive?(data_type)
            data = DataType.mapping(data_type)
            @parsed_param[:type], @parsed_param[:format] = data
          else
            @parsed_param[:type] = data_type
          end
          @parsed_param[:format] = settings[:format] if settings[:format].present?
        end

        # Swagger 2.0 has no object type outside the body, and Grape reads a non-body JSON param as one
        # JSON-encoded string, so document it as such. FormatData drops a scalar one that has nested params.
        def document_json_outside_body(settings, value_type)
          return if @parsed_param[:in] == 'body' || !DataType.json?(settings[:type])

          @parsed_param[:type] = 'string'
          @parsed_param[:format] ||= 'json'
          @parsed_param[:json_scalar] = true unless value_type[:is_array]
        end

        def document_add_extensions(settings)
          GrapeSwagger::DocMethods::Extensions.add_extensions_to_root(settings, @parsed_param)
        end

        def document_array_param(value_type, definitions)
          if value_type[:documentation].present?
            doc_type = value_type[:documentation][:type]
            type = DataType.mapping(doc_type) if doc_type && !DataType.request_primitive?(doc_type)
            collection_format = value_type[:documentation][:collectionFormat]
          end

          array_items = parse_array_item(
            definitions,
            type,
            value_type
          )

          @parsed_param[:items] = nest_array_items(array_items, value_type[:type])
          @parsed_param[:type] = 'array'
          @parsed_param[:collectionFormat] = collection_format if DataType.collections.include?(collection_format)
        end

        def nest_array_items(items, declared_type)
          depth = declared_type.to_s[/\A\[*/].size
          (depth - 1).times.reduce(items) { |inner, _| { type: 'array', items: inner } }
        end

        def parse_array_item(definitions, type, value_type)
          array_items = {}
          if definitions[value_type[:data_type]]
            array_items['$ref'] = "#/definitions/#{@parsed_param[:type]}"
          else
            array_items[:type] = type || @parsed_param[:type] == 'array' ? 'string' : @parsed_param[:type]
          end
          array_items[:format] = @parsed_param.delete(:format) if @parsed_param[:format]

          values = value_type[:values] || nil
          enum_or_range_values = parse_enum_or_range_values(values)
          array_items.merge!(enum_or_range_values) if enum_or_range_values

          default = value_type[:default]
          if default.is_a?(Array)
            @parsed_param[:default] = array_default(default, value_type)
          elsif default.present?
            array_items[:default] = default
          end

          set_additional_properties, additional_properties = parse_additional_properties(definitions, value_type)
          array_items[:additionalProperties] = additional_properties if set_additional_properties

          if value_type.key?(:items)
            GrapeSwagger::DocMethods::Extensions.add_extensions_to_root(value_type[:items], array_items)
          end

          array_items
        end

        def array_default(default, value_type)
          return default if @parsed_param[:in] == 'body' || !DataType.json?(value_type[:type])

          default.map { |d| d.is_a?(String) ? d : d.to_json }
        end

        def document_additional_properties(definitions, settings)
          set_additional_properties, additional_properties = parse_additional_properties(definitions, settings)
          @parsed_param[:additionalProperties] = additional_properties if set_additional_properties
        end

        def parse_additional_properties(definitions, settings)
          return false unless settings.key?(:additionalProperties) || settings.key?(:additional_properties)

          value =
            if settings.key?(:additionalProperties)
              GrapeSwagger::Errors::SwaggerSpecDeprecated.tell!(:additionalProperties)
              settings[:additionalProperties]
            else
              settings[:additional_properties]
            end

          parsed_value =
            if definitions[value.to_s]
              { '$ref': "#/definitions/#{value}" }
            elsif value.is_a?(Class)
              { type: DataType.call(value) }
            else
              value
            end

          [true, parsed_value]
        end

        def document_example(settings)
          return unless settings.key?(:example)

          key = @parsed_param[:in] == 'body' ? :example : :'x-example'
          @parsed_param[key] = settings[:example]
        end

        def param_type(value_type, consumes)
          param_type = value_type[:param_type] || value_type[:in]
          if !value_type[:is_array] && value_type[:path].include?("{#{value_type[:param_name]}}")
            'path'
          elsif param_type
            param_type
          elsif %w[POST PUT PATCH].include?(value_type[:method])
            if consumes.include?('application/x-www-form-urlencoded') || consumes.include?('multipart/form-data')
              'formData'
            else
              'body'
            end
          elsif value_type[:is_array] && !DataType.query_array_primitive?(value_type[:data_type])
            'formData'
          else
            'query'
          end
        end

        def document_length_limits(value_type)
          min_key, max_key = length_limit_keys(value_type)
          return unless min_key

          @parsed_param[min_key] = value_type[:min_length] if value_type.key?(:min_length)
          @parsed_param[max_key] = value_type[:max_length] if value_type.key?(:max_length)
        end

        # The pattern is only added to a schema with type string, which on an array is the one of its items. FormatData
        # adds the items that are still missing here. A Regexp is ignored: a Swagger pattern should be an ECMA 262 one,
        # without flags.
        def document_pattern(settings)
          pattern = settings[:pattern]
          return unless pattern.is_a?(String)

          schema = @parsed_param
          schema = schema[:items] while schema[:type] == 'array' && schema[:items]
          schema[:pattern] = pattern if %w[string array].include?(schema[:type])
        end

        def length_limit_keys(value_type)
          return %i[minItems maxItems] if value_type[:is_array]

          case value_type[:data_type]
          when 'string' then %i[minLength maxLength]
          when 'object' then %i[minProperties maxProperties]
          end
        end

        def parse_enum_or_range_values(values)
          case values
          when Proc
            parse_enum_or_range_values(values.call) if values.parameters.empty?
          when Range
            parse_range_values(values) if range_bounds_real?(values)
          when Array
            { enum: values }
          else
            { enum: [values] } if values
          end
        end

        def parse_range_values(values)
          range = { minimum: range_bound(values.begin), maximum: range_bound(values.end) }.compact
          range[:exclusiveMaximum] = true if values.exclude_end? && range.key?(:maximum)
          range
        end

        def range_bounds_real?(values)
          bounds = [values.begin, values.end].compact
          bounds.any? && bounds.all? { |bound| real_number?(bound) }
        end

        def real_number?(bound)
          bound.is_a?(Numeric) && bound.real?
        end

        # Only finite numbers are valid JSON; BigDecimal and Rational are emitted as Integer when whole, else Float.
        def range_bound(bound)
          return unless real_number?(bound) && bound.finite?
          return bound if bound.is_a?(Integer) || bound.is_a?(Float)

          bound.to_i == bound ? bound.to_i : bound.to_f
        end
      end
    end
  end
end
