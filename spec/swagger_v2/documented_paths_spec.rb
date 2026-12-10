# frozen_string_literal: true

require 'spec_helper'

# Grape 4.2 keeps a namespace to the settings declared above it, so a `version` declared after a namespace stops
# reaching its routes. The documentation has to follow whatever Grape serves, on every Grape release.
describe 'documented paths follow the routes Grape serves' do
  def app
    Class.new(Grape::API) do
      format :json

      namespace :things do
        get('/early') { {} }
      end

      version 'v9', using: :path

      namespace :others do
        get('/late') { {} }
      end

      add_swagger_documentation
    end
  end

  it 'documents only paths that answer' do
    get '/v9/swagger_doc'
    paths = JSON.parse(last_response.body)['paths'].keys

    expect(paths.size).to eq 2
    paths.each do |path|
      get path
      expect(last_response.status).to eq(200), "#{path} is documented but answers #{last_response.status}"
    end
  end
end
