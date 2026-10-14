# frozen_string_literal: true

require 'uri'

module GrapeSwagger
  module DocMethods
    # Builds output from routes in either Swagger 2.0 or OpenAPI 3.x format
    module OutputBuilder
      class << self
        def build(combi_routes, endpoint, target_class, options)
          if openapi3?(options[:openapi_version])
            build_openapi3(combi_routes, endpoint, target_class, options)
          else
            build_swagger2(combi_routes, endpoint, target_class, options)
          end
        end

        def tags_from(paths, options)
          tags = GrapeSwagger::DocMethods::TagNameDescription.build(paths)
          GrapeSwagger::DocMethods::RouteRules.merge_tags(tags, options[:tags])
        end

        private

        # Swagger 2.0 (including an explicit '2.0') always uses the original generator,
        # so there is a single producer of Swagger 2.0 output.
        def openapi3?(version)
          !GrapeSwagger::Exporter.legacy?(version)
        end

        def build_swagger2(combi_routes, endpoint, target_class, options)
          output = endpoint.swagger_object(
            target_class,
            endpoint.request,
            options
          )

          paths, definitions = endpoint.path_and_definition_objects(combi_routes, options)
          tags = tags_from(paths, options)

          output[:tags] = tags unless tags.empty? || paths.blank?
          output[:paths] = paths unless paths.blank?
          output[:definitions] = definitions unless definitions.blank?

          output
        end

        def build_openapi3(combi_routes, endpoint, target_class, options)
          version = options[:openapi_version]

          builder = GrapeSwagger::OpenAPI::Builder::Spec.new(
            endpoint, target_class, endpoint.request, options
          )
          spec = builder.build(combi_routes)

          oas31 = GrapeSwagger::Exporter.for_version(version) == GrapeSwagger::Exporter::OAS31
          if oas31
            apply_oas31_options(spec, options)
          elsif options[:webhooks] || options[:json_schema_dialect]
            warn "grape-swagger: webhooks and json_schema_dialect need openapi_version '3.1'; ignored for '#{version}'"
          end

          GrapeSwagger::Exporter.export(spec, version: version)
        end

        def apply_oas31_options(spec, options)
          dialect = options[:json_schema_dialect]
          if dialect
            unless absolute_uri?(dialect)
              raise ArgumentError, "json_schema_dialect must be an absolute URI, got #{dialect.inspect}"
            end

            spec.json_schema_dialect = dialect
          end
          Webhooks.apply(spec, options[:webhooks]) if options[:webhooks]
        end

        def absolute_uri?(value)
          URI.parse(value.to_s).absolute?
        rescue URI::InvalidURIError
          false
        end
      end
    end
  end
end
