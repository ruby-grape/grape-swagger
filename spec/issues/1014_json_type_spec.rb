# frozen_string_literal: true

require 'spec_helper'

describe '#1014 JSON params are not documented with the invalid type json' do
  let(:app) do
    Class.new(Grape::API) do
      format :json

      params do
        requires :records, type: Array[JSON]
      end
      get '/query' do
        {}
      end

      params do
        requires :filter, type: JSON
      end
      get '/filter' do
        {}
      end

      params do
        optional :filter, type: JSON, default: {}, documentation: { format: 'uri' }
        optional :hash_param, type: Hash, documentation: { format: 'json' }
        optional :list, type: Array[JSON], default: [{ a: 1 }]
      end
      get '/options' do
        {}
      end

      params do
        requires :list, type: Array[JSON] do
          requires :id, type: Integer
        end
      end
      get '/nested_array' do
        {}
      end

      params do
        requires :nested, type: JSON do
          requires :id, type: Integer
        end
      end
      get '/nested' do
        {}
      end

      params do
        requires :record, type: JSON
        requires :records, type: Array[JSON]
      end
      post '/body' do
        {}
      end

      add_swagger_documentation
    end
  end

  subject do
    get '/swagger_doc'
    JSON.parse(last_response.body)
  end

  it 'documents the items of a non-body Array[JSON] parameter as a JSON string' do
    param = subject['paths']['/query']['get']['parameters'].first
    expect(param['items']).to eq('type' => 'string', 'format' => 'json')
  end

  it 'documents a non-body JSON parameter as a JSON string' do
    expect(subject['paths']['/filter']['get']['parameters']).to eql(
      [{ 'in' => 'query', 'name' => 'filter', 'type' => 'string', 'format' => 'json', 'required' => true }]
    )
  end

  it 'documents only the nested parameters of a non-body JSON parameter with nested params' do
    expect(subject['paths']['/nested']['get']['parameters'].map { |p| p['name'] }).to eq(['nested[id]'])
  end

  it 'keeps a user format and serializes an object default of a non-body JSON parameter' do
    filter = subject['paths']['/options']['get']['parameters'].find { |p| p['name'] == 'filter' }
    expect(filter).to include('type' => 'string', 'format' => 'uri', 'default' => '{}')
  end

  it 'serializes the object defaults of a non-body Array[JSON] parameter' do
    list = subject['paths']['/options']['get']['parameters'].find { |p| p['name'] == 'list' }
    expect(list).to include('items' => { 'type' => 'string', 'format' => 'json' }, 'default' => ['{"a":1}'])
  end

  it 'documents only the nested parameters of a non-body Array[JSON] parameter with nested params' do
    expect(subject['paths']['/nested_array']['get']['parameters'].map { |p| p['name'] }).to eq(['list[id]'])
  end

  it 'documents JSON and Array[JSON] body properties as object' do
    expect(subject['definitions']['postBody']['properties']).to eql(
      'record' => { 'type' => 'object' },
      'records' => { 'type' => 'array', 'items' => { 'type' => 'object' } }
    )
  end
end
