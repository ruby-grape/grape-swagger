# frozen_string_literal: true

require 'spec_helper'

describe '#820 pattern of params' do
  let(:app) do
    Class.new(Grape::API) do
      format :json

      helpers do
        params :documented do
          requires :zip, type: String, documentation: { pattern: '^\d{5}$' }
          optional :code, type: String, documentation: { pattern: /\A[A-Z]+\z/i }
          optional :tags, type: [String], documentation: { pattern: '^\w+$' }
          optional :list, type: Array, documentation: { pattern: '^\w+$' }
          optional :bare, type: String, documentation: { type: Array, pattern: '^\d+$' }
          optional :count, type: Integer, documentation: { pattern: '^\d+$' }
          optional :counts, type: [Integer], documentation: { pattern: '^\d+$' }
          optional :plain, type: String
        end
      end

      params { use :documented }
      get('/query') { {} }

      desc 'Form params', consumes: ['application/x-www-form-urlencoded']
      params { use :documented }
      post('/form') { {} }

      desc 'Body params', consumes: ['application/json']
      params { use :documented }
      post('/body') { {} }

      desc 'Nested body params', consumes: ['application/json']
      params do
        requires :address, type: Hash, documentation: { type: String, pattern: '^PARENT$' } do
          requires :zip, type: String, documentation: { pattern: '^\d{5}$' }
        end
        requires :lines, type: Array, documentation: { pattern: '^PARENT$' } do
          requires :sku, type: String, documentation: { pattern: '^[A-Z]{3}$' }
        end
        requires :parts, type: Array, documentation: { type: String, pattern: '^PARENT$' } do
          requires :sku, type: String, documentation: { pattern: '^[A-Z]{3}$' }
        end
        requires :matrix, type: Array, documentation: { type: '[[String]]', pattern: '^PARENT$' } do
          requires :sku, type: String, documentation: { pattern: '^[A-Z]{3}$' }
        end
      end
      post('/nested_body') { {} }

      desc 'Nested form params', consumes: ['application/x-www-form-urlencoded']
      params do
        requires :lines, type: Array do
          requires :sku, type: String, documentation: { pattern: '^[A-Z]{3}$' }
          requires :code, type: String, documentation: { type: Array, pattern: '^[A-Z]{3}$' }
        end
      end
      post('/nested_form') { {} }

      params do
        requires :address, type: Hash, documentation: { type: String, pattern: '^PARENT$' } do
          requires :zip, type: String
        end
      end
      get('/group') { {} }

      params do
        requires :id, type: String, documentation: { pattern: '^[a-f0-9]+$' }
      end
      get('/path/:id') { {} }

      add_swagger_documentation
    end
  end

  let(:documentation) do
    get '/swagger_doc'
    JSON.parse(last_response.body)
  end

  def parameters(path, method)
    documentation['paths'][path][method]['parameters'].to_h { |param| [param['name'], param] }
  end

  def body_properties(path)
    documentation['definitions'][parameters(path, 'post').values.first['schema']['$ref'].split('/').last]['properties']
  end

  shared_examples 'documented patterns' do
    it 'documents the pattern of a string' do
      expect(schemas['zip']).to include('type' => 'string', 'pattern' => '^\d{5}$')
    end

    it 'ignores a Regexp' do
      expect(schemas['code']).not_to have_key('pattern')
    end

    it 'documents the pattern of an array of strings on its items' do
      expect(schemas['tags']['items']).to eq('type' => 'string', 'pattern' => '^\w+$')
      expect(schemas['list']['items']).to eq('type' => 'string', 'pattern' => '^\w+$')
      expect(schemas['tags']).not_to have_key('pattern')
    end

    it 'does not document a pattern on other types' do
      expect(schemas['bare']).to include('type' => 'array')
      expect(schemas['bare']).not_to have_key('pattern')
      expect(schemas['count']).not_to have_key('pattern')
      expect(schemas['counts']).not_to have_key('pattern')
      expect(schemas['counts']['items']).to eq('type' => 'integer', 'format' => 'int32')
    end

    it 'does not add a pattern to other params' do
      expect(schemas['plain']).not_to have_key('pattern')
    end
  end

  context 'with query params' do
    let(:schemas) { parameters('/query', 'get') }

    it_behaves_like 'documented patterns'
  end

  context 'with form params' do
    let(:schemas) { parameters('/form', 'post') }

    it_behaves_like 'documented patterns'
  end

  context 'with body params' do
    let(:schemas) { body_properties('/body') }

    it_behaves_like 'documented patterns'
  end

  it 'documents the pattern of a path param' do
    expect(parameters('/path/{id}', 'get')['id']).to include('in' => 'path', 'pattern' => '^[a-f0-9]+$')
  end

  it 'documents the pattern of nested body params' do
    properties = body_properties('/nested_body')

    expect(properties['address']['properties']['zip']).to eq('type' => 'string', 'pattern' => '^\d{5}$')
    expect(properties['lines']['items']['properties']['sku']).to eq('type' => 'string', 'pattern' => '^[A-Z]{3}$')
  end

  it 'does not document the pattern of a param on the objects its nested params make' do
    properties = body_properties('/nested_body')

    expect(properties['address']).not_to have_key('pattern')
    expect(properties['lines']['items']).not_to have_key('pattern')
    expect(properties['parts']['items']).to include('type' => 'object')
    expect(properties['parts']['items']).not_to have_key('pattern')
    expect(properties['matrix'].to_json).not_to include('PARENT')
  end

  it 'documents the pattern of a group documented as a string' do
    expect(parameters('/group', 'get')['address']).to include('type' => 'string', 'pattern' => '^PARENT$')
  end

  it 'documents the pattern of form params nested in an array on their items' do
    parameters('/nested_form', 'post').values_at('lines[sku]', 'lines[code]').each do |param|
      expect(param).to include('type' => 'array', 'items' => { 'type' => 'string', 'pattern' => '^[A-Z]{3}$' })
      expect(param).not_to have_key('pattern')
    end
  end
end
