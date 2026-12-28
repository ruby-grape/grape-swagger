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
      stub_const('Pets', Module.new)
      stub_const('VersionString', Class.new do
        def self.parse(_value)
          new
        end
      end)
      stub_const('Pets::Owner', Class.new(Grape::Entity) do
        expose :id, documentation: { type: Integer }
      end)
      stub_const('Pets::Dog', Class.new(Grape::Entity) do
        expose :name, documentation: { type: :string }
        expose :owner, using: Pets::Owner, documentation: { type: Pets::Owner }
        expose :token, documentation: { type: String, in: 'header', required: true }
      end)

      Class.new(Grape::API) do
        desc 'Fetch a dog' do
          success model: Pets::Dog
        end
        params do
          optional :version, type: VersionString
          optional :size, type: String, documentation: { type: 'Size' }
        end
        get('/dogs') { {} }
        add_swagger_documentation
      end
    end

    around do |example|
      original = GrapeSwagger.schema_name_generator
      GrapeSwagger.schema_name_generator = ->(model) { "Custom#{model.to_s.split('::').last}" }
      example.run
    ensure
      GrapeSwagger.schema_name_generator = original
    end

    it 'uses the generated names for definitions and their response and nested references' do
      get '/swagger_doc'
      document = JSON.parse(last_response.body)
      dog = document.fetch('definitions').fetch('CustomDog')

      expect(document.dig('paths', '/dogs', 'get', 'responses', '200', 'schema', '$ref')).to eq('#/definitions/CustomDog')
      expect(dog.dig('properties', 'owner', '$ref')).to eq('#/definitions/CustomOwner')
      expect(document['definitions']).to have_key('CustomOwner')
      expect(dog.dig('properties', 'name', 'type')).to eq('string')
      expect(dog['properties']).not_to have_key('token')
      expect(dog['required']).to eq(%w[name owner])
    end

    it 'passes model classes to the generator and preserves other parameter types' do
      GrapeSwagger.schema_name_generator = ->(model) { "Api#{model.name.split('::').last}" }
      get '/swagger_doc'
      document = JSON.parse(last_response.body)
      operation = document.dig('paths', '/dogs', 'get')

      expect(operation['parameters']).to include(
        include('name' => 'version', 'type' => 'VersionString'),
        include('name' => 'size', 'type' => 'Size')
      )
      expect(operation.dig('responses', '200', 'schema', '$ref')).to eq('#/definitions/ApiDog')
      expect(document['definitions']).to have_key('ApiDog')
    end

    context 'when a documentation type names a model with an entity_name' do
      let(:app) do
        stub_const('NamedPet', Class.new(Grape::Entity) do
          def self.entity_name
            'PetRecord'
          end

          expose :id, documentation: { type: Integer }
        end)

        Class.new(Grape::API) do
          params do
            optional :pet, type: String, documentation: { type: 'NamedPet' }
          end
          post('/pets') { {} }
          add_swagger_documentation
        end
      end

      it 'keeps the literal type when using default naming' do
        GrapeSwagger.schema_name_generator = nil
        get '/swagger_doc'
        definitions = JSON.parse(last_response.body).fetch('definitions')

        expect(definitions.dig('postPets', 'properties', 'pet')).to include('type' => 'NamedPet')
      end

      it 'respects entity_name when custom naming is enabled' do
        get '/swagger_doc'
        definitions = JSON.parse(last_response.body).fetch('definitions')

        expect(definitions.dig('postPets', 'properties', 'pet', '$ref')).to eq('#/definitions/PetRecord')
        expect(definitions).to have_key('PetRecord')
      end
    end

    it 'rejects a non-callable generator at configuration time' do
      expect { GrapeSwagger.schema_name_generator = false }.to raise_error(ArgumentError, /schema_name_generator/)
    end

    [nil, :dog, 42, '', '  '].each do |result|
      it "identifies the generator and model when the result is #{result.inspect}" do
        GrapeSwagger.schema_name_generator = ->(_model) { result }

        expect { get '/swagger_doc' }.to raise_error(ArgumentError, /schema_name_generator.*Pets::Dog.*String/)
      end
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
