# frozen_string_literal: true

require 'spec_helper'

describe '#700 formats declared with content_type in produces and consumes' do
  let(:mounted_api) do
    Class.new(Grape::API) do
      content_type :csv, 'text/csv'

      desc 'uses its own and an inherited format', produces: %i[csv jsonapi]
      get('/mounted') { {} }
    end
  end

  let(:app) do
    mounted = mounted_api

    Class.new(Grape::API) do
      content_type :json, 'application/json'
      content_type :txt, 'text/markdown'
      content_type :jsonapi, 'application/vnd.api+json'
      parser :jsonapi, ->(body, _env) { JSON.parse(body) }
      default_format :json

      desc 'uses a custom format', produces: [:jsonapi], consumes: [:jsonapi]
      params { requires :name, type: String }
      post('/custom') { { name: params[:name] } }

      desc 'uses a redefined, a default and an explicit type', produces: [:txt, :binary, 'application/vdns']
      get('/mixed') { {} }

      mount mounted
      add_swagger_documentation
    end
  end

  let(:paths) do
    get '/swagger_doc'
    JSON.parse(last_response.body)['paths']
  end

  it 'documents the declared media type' do
    expect(paths['/custom']['post']).to include(
      'produces' => ['application/vnd.api+json'],
      'consumes' => ['application/vnd.api+json']
    )
  end

  it 'documents a consumes type that the endpoint accepts' do
    post '/custom', { name: 'a' }.to_json, 'CONTENT_TYPE' => paths['/custom']['post']['consumes'].first

    expect(last_response.status).to eq 201
  end

  it 'prefers a redefined type over the default, and keeps defaults and explicit types' do
    expect(paths['/mixed']['get']['produces']).to eq ['text/markdown', 'application/octet-stream', 'application/vdns']
  end

  it 'resolves formats of a mounted API, inherited ones included' do
    expect(paths['/mounted']['get']['produces']).to eq ['text/csv', 'application/vnd.api+json']
  end

  context 'when the API redefines :json and the route has no produces or consumes' do
    let(:app) do
      Class.new(Grape::API) do
        content_type :json, 'application/vnd.api+json'
        format :json

        params { requires :name, type: String }
        post('/default') { { name: params[:name] } }

        add_swagger_documentation
      end
    end

    it 'documents the redefined type, which the endpoint accepts and returns' do
      documented = paths['/default']['post']
      expect(documented).to include(
        'produces' => ['application/vnd.api+json'],
        'consumes' => ['application/vnd.api+json']
      )

      post '/default', { name: 'a' }.to_json, 'CONTENT_TYPE' => documented['consumes'].first

      expect(last_response.status).to eq 201
      expect(last_response.media_type).to eq documented['produces'].first
    end
  end
end
