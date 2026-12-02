# frozen_string_literal: true

require 'spec_helper'

describe '#1014 JSON params are documented as object' do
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

  it 'documents the items of an Array[JSON] parameter as object' do
    expect(subject['paths']['/query']['get']['parameters']).to eql(
      [
        { 'in' => 'formData', 'name' => 'records', 'type' => 'array', 'items' => { 'type' => 'object' },
          'required' => true }
      ]
    )
  end

  it 'documents JSON and Array[JSON] body properties as object' do
    expect(subject['definitions']['postBody']['properties']).to eql(
      'record' => { 'type' => 'object' },
      'records' => { 'type' => 'array', 'items' => { 'type' => 'object' } }
    )
  end
end
