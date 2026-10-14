# frozen_string_literal: true

require 'spec_helper'

describe 'OpenAPI 3.x response fixes' do
  let(:responses) { JSON.parse(get('/swagger_doc').body).dig('paths', '/x', 'get', 'responses') }

  context 'with two entries for the same status code' do
    let(:app) do
      Class.new(Grape::API) do
        desc 'x', failure: [{ code: 400, message: 'first' }, { code: 400, message: 'second' }]
        get('/x') { {} }
        add_swagger_documentation(openapi_version: '3.0')
      end
    end

    it 'keeps the first description' do
      expect(responses.dig('400', 'description')).to eq 'first'
    end
  end

  context 'with an error response on an array route' do
    let(:app) do
      entity = Class.new(Grape::Entity) { expose :message }
      stub_const('ResponseErrorEntity', entity)
      Class.new(Grape::API) do
        format :json
        desc 'x', is_array: true, failure: [{ code: 404, message: 'nf', model: ResponseErrorEntity }]
        get('/x') { {} }
        add_swagger_documentation(openapi_version: '3.0', models: [ResponseErrorEntity])
      end
    end

    it 'does not wrap the error schema in an array' do
      expect(responses.dig('404', 'content', 'application/json', 'schema')).to eq('$ref' => '#/components/schemas/ResponseErrorEntity')
    end
  end

  context 'with a response example for the status code' do
    let(:app) do
      example = { 'application/json' => { 'id' => 7 } }
      entity = Class.new(Grape::Entity) { expose :id }
      stub_const('ResponseFixtureEntity', entity)
      Class.new(Grape::API) do
        format :json
        desc 'x', success: { code: 200, model: ResponseFixtureEntity, examples: example }
        get('/x') { {} }
        add_swagger_documentation(openapi_version: '3.0', models: [ResponseFixtureEntity])
      end
    end

    it 'puts the example on the matching media type' do
      expect(responses.dig('200', 'content', 'application/json', 'example')).to eq('id' => 7)
    end
  end
end
