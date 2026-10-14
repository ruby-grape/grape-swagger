# frozen_string_literal: true

require 'spec_helper'

describe 'OpenAPI 3.1 webhook and dialect fixes' do
  describe GrapeSwagger::DocMethods::Webhooks do
    let(:spec_doc) { GrapeSwagger::OpenAPI::Document.new }

    it 'rejects a webhook that is not a Hash' do
      expect { described_class.apply(spec_doc, 'ev' => nil) }.to raise_error(ArgumentError, /ev/)
    end

    def export_webhooks(webhooks)
      doc = GrapeSwagger::OpenAPI::Document.new
      described_class.apply(doc, webhooks)
      GrapeSwagger::Exporter.export(doc, version: '3.1')[:webhooks]
    end

    it 'keeps $ref values inside example payloads' do
      webhooks = export_webhooks(
        'ev' => { 'post' => { 'requestBody' => { 'content' => { 'application/json' => {
          'example' => { '$ref' => '#/definitions/Pet' }
        } } } } }
      )

      expect(webhooks['ev'].dig(:post, :requestBody, :content, :'application/json', :example)).to eq('$ref': '#/definitions/Pet')
    end

    it 'keeps an empty media type object' do
      webhooks = export_webhooks(
        'ev' => { 'post' => { 'requestBody' => { 'content' => { 'application/json' => {} } } } }
      )

      expect(webhooks['ev'].dig(:post, :requestBody, :content)).to eq(:'application/json' => {})
    end

    it 'rewrites a property named example as a schema' do
      webhooks = export_webhooks(
        'ev' => { 'post' => { 'requestBody' => { 'content' => { 'application/json' => {
          'schema' => { 'properties' => { 'example' => { '$ref' => '#/definitions/Pet' } } }
        } } } } }
      )

      schema = webhooks['ev'].dig(:post, :requestBody, :content, :'application/json', :schema)
      expect(schema.dig(:properties, :example, :$ref)).to eq('#/components/schemas/Pet')
    end
  end

  context 'with a json_schema_dialect that is not a URI' do
    let(:app) do
      Class.new(Grape::API) do
        get('/x') { {} }
        add_swagger_documentation(openapi_version: '3.1', json_schema_dialect: 'not a uri')
      end
    end

    it 'refuses to build the document' do
      expect { get('/swagger_doc') }.to raise_error(ArgumentError, /absolute URI/)
    end
  end
end
