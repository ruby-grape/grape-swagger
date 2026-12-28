# frozen_string_literal: true

require 'spec_helper'

describe 'nullable extension in Swagger 2.0' do
  let(:app) do
    Class.new(Grape::API) do
      namespace :items do
        params do
          optional :nickname, type: String, documentation: { nullable: true }
          optional :regular_field, type: String
          optional :details, type: Hash, documentation: { nullable: true } do
            optional :note, type: String, documentation: { nullable: true }
          end
        end
        post do
          { message: 'created' }
        end

        params do
          optional :search, type: String, documentation: { nullable: true }
          optional :tags, type: [String], documentation: { nullable: true }
        end
        get do
          []
        end
      end

      add_swagger_documentation
    end
  end

  subject do
    get '/swagger_doc'
    JSON.parse(last_response.body)
  end

  describe 'body parameters (POST)' do
    it 'uses x-nullable extension in definition schema' do
      definition = subject['definitions']['postItems']
      props = definition['properties']

      expect(props['details']['x-nullable']).to eq(true)
      expect(props['details']['properties']['note']['x-nullable']).to eq(true)
      expect(props['nickname']['x-nullable']).to eq(true)
      expect(props['nickname']).not_to have_key('nullable')
      expect(props['regular_field']).not_to have_key('x-nullable')
      expect(props['regular_field']).not_to have_key('nullable')
    end
  end

  describe 'query parameters (GET)' do
    it 'uses x-nullable extension for query params' do
      params = subject['paths']['/items']['get']['parameters']
      nullable_param = params.find { |p| p['name'] == 'search' }

      expect(params.find { |p| p['type'] == 'array' }).to include('x-nullable' => true)
      expect(nullable_param['x-nullable']).to eq(true)
      expect(nullable_param).not_to have_key('nullable')
    end
  end

  describe 'overlapping extensions' do
    let(:app) do
      Class.new(Grape::API) do
        params do
          optional :legacy, type: String, documentation: { nullable: true, x: { nullable: true } }
          optional :conflict, type: String, documentation: { nullable: true, x: { nullable: false } }
        end
        get('/items') { [] }
        add_swagger_documentation
      end
    end

    it 'writes x-nullable once per parameter and gives nullable: true precedence' do
      params = subject['paths']['/items']['get']['parameters']
      expect(params.size).to eq(2)
      expect(params).to all(include('x-nullable' => true))
      expect(last_response.body.scan('"x-nullable"').size).to eq(2)
    end
  end
end
