# frozen_string_literal: true

module GrapeSwagger
  module DocMethods
    class BuildModelDefinition
      class << self
        def build(_model, properties, required, other_def_properties = {})
          if required.is_a?(Array)
            property_keys = properties.keys.map(&:to_s)
            required = required.select { |name| property_keys.include?(name.to_s) }
          end

          object_definition(properties, required, other_def_properties)
        end

        def parse_params_from_model(parsed_response, model, model_name)
          if parsed_response.is_a?(Hash) && parsed_response.keys.first == :allOf
            refs_or_models = parsed_response[:allOf]
            parsed = parse_refs_and_models(refs_or_models, model)

            {
              allOf: parsed
            }
          else
            properties, required = parsed_response
            if properties.nil?
              raise GrapeSwagger::Errors::SwaggerSpec,
                    "Empty model #{model_name}, swagger 2.0 doesn't support empty definitions."
            end
            properties, other_def_properties = parse_properties(properties)

            build(
              model, properties, required, other_def_properties
            )
          end
        end

        def parse_properties(properties)
          other_properties = {}

          discriminator_key, discriminator_value =
            properties.find do |_key, value|
              value[:documentation].try(:[], :is_discriminator)
            end

          if discriminator_key
            discriminator_value.delete(:documentation)
            properties[discriminator_key] = discriminator_value

            other_properties[:discriminator] = discriminator_key
          end

          [properties, other_properties]
        end

        def parse_refs_and_models(refs_or_models, _model)
          refs_or_models.map do |ref_or_models|
            if ref_or_models.is_a?(Hash) && ref_or_models.keys.first == '$ref'
              ref_or_models
            else
              properties, required = ref_or_models
              # An allOf member can require a property declared by a sibling.
              object_definition(properties, required)
            end
          end
        end

        private

        def object_definition(properties, required, other_def_properties = {})
          definition = { type: 'object', properties: properties }.merge(other_def_properties)
          definition[:required] = required if required.is_a?(Array) && required.any?
          definition
        end
      end
    end
  end
end
