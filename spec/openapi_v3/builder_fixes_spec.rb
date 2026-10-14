# frozen_string_literal: true

require 'spec_helper'

describe 'OpenAPI 3.x builder fixes' do
  def openapi_doc(api_class)
    JSON.parse(api_class.new.call(Rack::MockRequest.env_for('/swagger_doc')).last.first)
  end

  context 'without schemes' do
    let(:app) do
      Class.new(Grape::API) do
        get('/x') { {} }
        add_swagger_documentation(openapi_version: '3.0')
      end
    end

    it 'uses the request scheme for servers' do
      doc = JSON.parse(get('/swagger_doc', {}, 'rack.url_scheme' => 'http').body)

      expect(doc['servers'].map { |s| s['url'] }).to all(start_with('http://'))
    end
  end

  context 'with info vendor extensions' do
    let(:app) do
      Class.new(Grape::API) do
        get('/x') { {} }
        add_swagger_documentation(openapi_version: '3.0', info: { x: { 'logo' => 'a.png' } })
      end
    end

    it 'keeps info x: as an x- extension' do
      expect(JSON.parse(get('/swagger_doc').body)['info']).to include('x-logo' => 'a.png')
    end
  end

  context 'with a desc x: extension on an operation' do
    let(:app) do
      Class.new(Grape::API) do
        desc 'Get', x: { 'codegen' => 'skip' }
        get('/x') { {} }
        add_swagger_documentation(openapi_version: '3.0')
      end
    end

    it 'keeps the description x: as an operation extension' do
      expect(JSON.parse(get('/swagger_doc').body).dig('paths', '/x', 'get')).to include('x-codegen' => 'skip')
    end
  end

  context 'with a response for every operation' do
    let(:app) do
      Class.new(Grape::API) do
        get('/x') { {} }
        add_swagger_documentation(openapi_version: '3.0')
      end
    end

    it 'emits responses on each operation' do
      expect(JSON.parse(get('/swagger_doc').body).dig('paths', '/x', 'get', 'responses')).to be_present
    end
  end

  context 'with security definitions under string keys' do
    let(:app) do
      Class.new(Grape::API) do
        get('/x') { {} }
        add_swagger_documentation(
          openapi_version: '3.0',
          security_definitions: { 'api_key' => { 'type' => 'apiKey', 'name' => 'X-Key', 'in' => 'header' } }
        )
      end
    end

    it 'keeps the fields of a definition with string keys' do
      scheme = JSON.parse(get('/swagger_doc').body).dig('components', 'securitySchemes', 'api_key')

      expect(scheme).to include('type' => 'apiKey', 'name' => 'X-Key', 'in' => 'header')
    end
  end

  describe 'parameter schemas' do
    let(:builder) { GrapeSwagger::OpenAPI::Builder::SchemaBuilder.new }

    it 'maps a Ruby class and its name to the same OpenAPI type' do
      expect(builder.send(:build_from_param, type: Integer).type).to eq 'integer'
      expect(builder.send(:build_from_param, type: 'Integer').type).to eq 'integer'
    end

    it 'keeps a oneOf composition' do
      schema = builder.send(:build_from_param, oneOf: [{ '$ref' => '#/definitions/A' }, { '$ref' => '#/definitions/B' }])

      expect(schema.one_of.map(&:canonical_name)).to eq %w[A B]
    end
  end
end
