# frozen_string_literal: true

require 'spec_helper'

describe GrapeSwagger::DocMethods::BuildModelDefinition do
  it 'allows an allOf member to require a property from a sibling reference' do
    ref = { '$ref' => '#/definitions/Pet' }
    properties = { bark: { type: 'boolean' } }
    definition = described_class.parse_params_from_model({ allOf: [ref, [properties, %i[name bark]]] }, nil, 'Dog')

    expect(definition[:allOf].last[:required]).to eq(%i[name bark])
  end

  describe '.build' do
    it 'keeps only required names that exist as properties' do
      properties = { id: { type: 'integer' }, 'name' => { type: 'string' } }

      definition = described_class.build(nil, properties, %i[id name secret])

      expect(definition[:required]).to eq(%i[id name])
    end

    it 'omits required when none of the names is a property' do
      definition = described_class.build(nil, { id: { type: 'integer' } }, [:hidden])

      expect(definition).not_to have_key(:required)
    end
  end
end
