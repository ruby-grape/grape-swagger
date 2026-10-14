# frozen_string_literal: true

require 'spec_helper'

describe 'OpenAPI 3.x parameter and request body fixes' do
  def doc
    JSON.parse(get('/swagger_doc').body)
  end

  describe 'array length limits' do
    let(:builder) { Object.new.extend(GrapeSwagger::OpenAPI::Builder::ParamSchemaBuilder) }

    it 'documents an array limit as minItems and maxItems' do
      schema = GrapeSwagger::OpenAPI::Schema.new(type: 'array')
      builder.send(:apply_constraints_to_schema, schema, min_length: 1, max_length: 3)

      expect([schema.min_items, schema.max_items]).to eq [1, 3]
      expect(schema.min_length).to be_nil
    end
  end

  context 'with values on an array parameter' do
    let(:app) do
      Class.new(Grape::API) do
        params { optional :ids, type: [Integer], values: [1, 2] }
        get('/x') { {} }
        add_swagger_documentation(openapi_version: '3.0')
      end
    end

    it 'puts the enum on the items' do
      schema = doc.dig('paths', '/x', 'get', 'parameters').find { |p| p['name'] == 'ids' }['schema']

      expect(schema['items']).to include('enum' => [1, 2])
      expect(schema).not_to have_key('enum')
    end
  end

  context 'with a documented type override' do
    let(:app) do
      Class.new(Grape::API) do
        params { optional :n, type: String, documentation: { type: 'Integer' } }
        get('/x') { {} }
        add_swagger_documentation(openapi_version: '3.0')
      end
    end

    it 'uses the documented type' do
      schema = doc.dig('paths', '/x', 'get', 'parameters').find { |p| p['name'] == 'n' }['schema']

      expect(schema).to include('type' => 'integer')
    end
  end

  context 'with a single file parameter' do
    let(:app) do
      Class.new(Grape::API) do
        params { requires :upload, type: File }
        post('/x') { {} }
        add_swagger_documentation(openapi_version: '3.0')
      end
    end

    it 'describes the body as multipart form data' do
      content = doc.dig('paths', '/x', 'post', 'requestBody', 'content')

      expect(content.keys).to eq ['multipart/form-data']
    end
  end

  context 'with a file next to other fields' do
    let(:app) do
      Class.new(Grape::API) do
        params do
          requires :upload, type: File
          requires :name, type: String
        end
        post('/x') { {} }
        add_swagger_documentation(openapi_version: '3.0')
      end
    end

    it 'describes the body as multipart form data' do
      expect(doc.dig('paths', '/x', 'post', 'requestBody', 'content').keys).to eq ['multipart/form-data']
    end
  end

  context 'with a file parameter on GET' do
    let(:app) do
      Class.new(Grape::API) do
        params { optional :f, type: File }
        get('/x') { {} }
        add_swagger_documentation(openapi_version: '3.0')
      end
    end

    it 'does not give the operation a request body' do
      expect(doc.dig('paths', '/x', 'get')).not_to have_key('requestBody')
    end
  end

  context 'with a range of values on an array parameter' do
    let(:app) do
      Class.new(Grape::API) do
        params { optional :ids, type: [Integer], values: 1..5 }
        get('/x') { {} }
        add_swagger_documentation(openapi_version: '3.0')
      end
    end

    it 'puts the bounds on the items' do
      schema = doc.dig('paths', '/x', 'get', 'parameters').find { |p| p['name'] == 'ids' }['schema']

      expect(schema['items']).to include('minimum' => 1, 'maximum' => 5)
      expect(schema).not_to have_key('minimum')
    end
  end

  context 'with required fields only inside an optional container' do
    let(:app) do
      Class.new(Grape::API) do
        params do
          optional :d, type: Hash do
            requires :e, type: String
          end
        end
        post('/x') { {} }
        add_swagger_documentation(openapi_version: '3.0')
      end
    end

    it 'does not make the request body required' do
      expect(doc.dig('paths', '/x', 'post', 'requestBody', 'required')).to be false
    end
  end

  context 'with additional_properties of a Ruby Float' do
    let(:app) do
      Class.new(Grape::API) do
        params { optional :h, type: Hash, documentation: { additional_properties: Float } }
        get('/x') { {} }
        add_swagger_documentation(openapi_version: '3.0')
      end
    end

    it 'documents the value as a number, not a Ruby class name' do
      schema = doc.dig('paths', '/x', 'get', 'parameters').find { |p| p['name'] == 'h' }['schema']

      expect(schema['additionalProperties']).to eq('type' => 'number', 'format' => 'float')
    end
  end
end
