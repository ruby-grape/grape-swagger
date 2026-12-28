# frozen_string_literal: true

require 'spec_helper'

describe 'license hash and custom schema_name_generator in Swagger 2.0' do
  describe 'license as a hash' do
    let(:app) do
      Class.new(Grape::API) do
        get('/x') { {} }
        add_swagger_documentation(info: { license: { name: 'MIT', url: 'https://opensource.org/licenses/MIT' } })
      end
    end

    it 'emits the license name and url' do
      get '/swagger_doc'
      expect(JSON.parse(last_response.body)['info']['license']).to eq(
        'name' => 'MIT', 'url' => 'https://opensource.org/licenses/MIT'
      )
    end
  end

  describe 'license as a hash with string keys (YAML or JSON config)' do
    let(:app) do
      Class.new(Grape::API) do
        get('/x') { {} }
        add_swagger_documentation(info: { license: { 'name' => 'MIT', 'url' => 'https://opensource.org/licenses/MIT' } })
      end
    end

    it 'emits the license name and url' do
      get '/swagger_doc'
      expect(JSON.parse(last_response.body)['info']['license']).to eq(
        'name' => 'MIT', 'url' => 'https://opensource.org/licenses/MIT'
      )
    end
  end

  describe 'license_url fallback' do
    let(:license) { { name: 'MIT' } }
    let(:app) do
      configured_license = license
      Class.new(Grape::API) do
        get('/x') { {} }
        add_swagger_documentation(info: { license: configured_license, license_url: 'https://example.org/license' })
      end
    end

    it 'uses license_url when the hash omits the URL' do
      get '/swagger_doc'
      expect(JSON.parse(last_response.body)['info']['license']).to eq('name' => 'MIT', 'url' => 'https://example.org/license')
    end

    context 'with a blank URL' do
      let(:license) { { name: 'MIT', url: ' ' } }

      it 'falls back to license_url' do
        get '/swagger_doc'
        expect(JSON.parse(last_response.body)['info']['license']['url']).to eq('https://example.org/license')
      end
    end

    context 'without a name' do
      let(:license) { { url: 'https://example.org' } }

      it 'omits the license' do
        get '/swagger_doc'
        expect(JSON.parse(last_response.body)['info']).not_to have_key('license')
      end
    end
  end

  describe 'schema_name_generator' do
    let(:app) do
      Class.new(Grape::API) do
        get('/x') { {} }
        add_swagger_documentation
      end
    end

    around do |example|
      original = GrapeSwagger.instance_variable_get(:@schema_name_generator)
      GrapeSwagger.schema_name_generator = ->(model) { "Custom#{model.to_s.split('::').last}" }
      example.run
    ensure
      GrapeSwagger.instance_variable_set(:@schema_name_generator, original)
    end

    it 'names models through the configured generator' do
      stub_const('Pets', Module.new)
      stub_const('Pets::Dog', Class.new)

      expect(GrapeSwagger::DocMethods::DataType.parse_entity_name(Pets::Dog)).to eq('CustomDog')
    end

    it 'rejects a non-callable generator at configuration time' do
      expect { GrapeSwagger.schema_name_generator = false }.to raise_error(ArgumentError, /schema_name_generator/)
    end

    it 'restores the default naming convention with nil' do
      GrapeSwagger.schema_name_generator = nil
      expect(GrapeSwagger::DocMethods::DataType.parse_entity_name('Pets::Dog')).to eq('Pets_Dog')
    end

    it 'prefers the model entity_name' do
      model = Class.new do
        def self.entity_name
          'Puppy'
        end
      end
      expect(GrapeSwagger::DocMethods::DataType.parse_entity_name(model)).to eq('Puppy')
    end

    it 'leaves lowercase documentation types such as string and object alone' do
      expect(GrapeSwagger::DocMethods::DataType.call(:integer)).to eq('integer')
      expect(GrapeSwagger::DocMethods::DataType.call(type: :string)).to eq('string')
      expect(GrapeSwagger::DocMethods::DataType.call(type: :object)).to eq('object')
      expect(GrapeSwagger::DocMethods::DataType.call('string')).to eq('string')
      expect(GrapeSwagger::DocMethods::DataType.call(type: 'object')).to eq('object')
    end
  end
end
