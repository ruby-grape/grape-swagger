# frozen_string_literal: true

require 'spec_helper'

describe GrapeSwagger::Exporter::Base do
  let(:exporter) { described_class.allocate }

  describe 'compact_hash' do
    it 'keeps nil values inside example and default data' do
      input = { example: { 'a' => nil, 'b' => 1 }, default: { 'a' => nil } }

      expect(exporter.send(:compact_hash, input)).to eq(input)
    end

    it 'keeps nil values inside vendor extensions' do
      input = { 'x-meta' => { 'a' => nil, 'b' => 1 } }

      expect(exporter.send(:compact_hash, input)).to eq(input)
    end

    it 'keeps a property named like a keyword and still compacts its schema' do
      input = { 'properties' => { 'example' => { 'type' => 'string', 'description' => nil } } }

      expect(exporter.send(:compact_hash, input)).to eq('properties' => { 'example' => { 'type' => 'string' } })
    end

    it 'keeps an empty schema as a property' do
      input = { 'properties' => { 'any' => {} } }

      expect(exporter.send(:compact_hash, input)).to eq(input)
    end

    it 'compacts a response whose code is named default' do
      input = { 'responses' => { 'default' => { 'description' => 'x', 'links' => nil } } }

      expect(exporter.send(:compact_hash, input)).to eq('responses' => { 'default' => { 'description' => 'x' } })
    end

    it 'keeps an empty component schema' do
      input = { 'components' => { 'schemas' => { 'Any' => {} } } }

      expect(exporter.send(:compact_hash, input)).to eq(input)
    end

    it 'compacts a component schema named like a keyword' do
      input = { 'components' => { 'schemas' => { 'example' => { 'type' => 'string', 'description' => nil } } } }

      expect(exporter.send(:compact_hash, input))
        .to eq('components' => { 'schemas' => { 'example' => { 'type' => 'string' } } })
    end

    it 'drops a nil entry from a component map' do
      expect(exporter.send(:compact_hash, { 'components' => { 'schemas' => { 'A' => nil, 'B' => {} } } }))
        .to eq('components' => { 'schemas' => { 'B' => {} } })
    end

    it 'compacts a component parameter named like a keyword' do
      input = { 'components' => { 'parameters' => { 'properties' => { 'in' => 'query', 'description' => nil } } } }

      expect(exporter.send(:compact_hash, input))
        .to eq('components' => { 'parameters' => { 'properties' => { 'in' => 'query' } } })
    end

    it 'keeps nil members of an enum' do
      input = { 'enum' => ['a', nil] }

      expect(exporter.send(:compact_hash, input)).to eq(input)
    end

    it 'rewrites discriminator mapping targets on a model schema' do
      discriminator = { propertyName: 'kind', mapping: { 'pet' => '#/definitions/Pet' } }
      schema = described_class.allocate.extend(GrapeSwagger::Exporter::SchemaExporter)

      expect(schema.send(:export_discriminator, discriminator)[:mapping])
        .to eq('pet' => '#/components/schemas/Pet')
    end

    it 'rewrites discriminator mapping targets' do
      schema = { 'discriminator' => { 'propertyName' => 'kind', 'mapping' => { 'pet' => '#/definitions/Pet' } } }

      expect(exporter.send(:rewrite_definition_refs, schema)).to eq(
        'discriminator' => { 'propertyName' => 'kind', 'mapping' => { 'pet' => '#/components/schemas/Pet' } }
      )
    end

    it 'still drops nil values from structural keys' do
      expect(exporter.send(:compact_hash, { 'name' => 'q', 'description' => nil })).to eq('name' => 'q')
    end
  end

  describe 'rewrite_definition_refs' do
    it 'rewrites references at any depth' do
      schema = { 'type' => 'array', 'items' => { '$ref' => '#/definitions/Pet' } }

      expect(exporter.send(:rewrite_definition_refs, schema))
        .to eq('type' => 'array', 'items' => { '$ref' => '#/components/schemas/Pet' })
    end

    it 'rewrites a property named like a keyword' do
      schema = { 'properties' => { 'default' => { '$ref' => '#/definitions/Pet' } } }

      expect(exporter.send(:rewrite_definition_refs, schema))
        .to eq('properties' => { 'default' => { '$ref' => '#/components/schemas/Pet' } })
    end

    it 'rewrites references inside additional properties' do
      schema = { 'additionalProperties' => { 'items' => { '$ref' => '#/definitions/Pet' } } }

      expect(exporter.send(:rewrite_definition_refs, schema))
        .to eq('additionalProperties' => { 'items' => { '$ref' => '#/components/schemas/Pet' } })
    end

    it 'does not rewrite references inside example data' do
      schema = { 'example' => { '$ref' => '#/definitions/Pet' } }

      expect(exporter.send(:rewrite_definition_refs, schema)).to eq(schema)
    end
  end

  describe 'GrapeSwagger::Exporter.export' do
    it 'requires the version keyword' do
      expect(GrapeSwagger::Exporter.method(:export).parameters).to include(%i[keyreq version])
    end
  end
end
