# frozen_string_literal: true

require 'spec_helper'

describe '#873 wildcard segments are documented as path params' do
  let(:app) do
    Class.new(Grape::API) do
      resource :books do
        get '*section/:title' do
          { message: 'hello world' }
        end
      end

      resource :files do
        get '*path' do
          { message: 'hello world' }
        end
      end

      resource :pages do
        params do
          requires :number, type: Integer, desc: 'Page number'
        end
        get '*number/preview' do
          { message: 'hello world' }
        end
      end

      add_swagger_documentation
    end
  end

  subject(:paths) do
    get '/swagger_doc'
    JSON.parse(last_response.body)['paths']
  end

  def parameter(path, name)
    paths[path]['get']['parameters'].find { |param| param['name'] == name }
  end

  specify do
    expect(paths.keys).to contain_exactly('/books/{section}/{title}', '/files/{path}', '/pages/{number}/preview')
  end

  it 'documents a wildcard segment as a string path param' do
    expect(parameter('/books/{section}/{title}', 'section')).to include('in' => 'path', 'type' => 'string', 'required' => true)
  end

  it 'keeps the default type of a dynamic segment next to it' do
    expect(parameter('/books/{section}/{title}', 'title')).to include('in' => 'path', 'type' => 'integer')
  end

  it 'documents a trailing wildcard segment' do
    expect(parameter('/files/{path}', 'path')).to include('in' => 'path', 'type' => 'string', 'required' => true)
  end

  it 'keeps the declared type and description' do
    expect(parameter('/pages/{number}/preview', 'number')).to include('in' => 'path', 'type' => 'integer', 'description' => 'Page number')
  end
end
