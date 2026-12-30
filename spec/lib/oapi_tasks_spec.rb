# frozen_string_literal: true

require 'spec_helper'
require 'tmpdir'

RSpec.describe GrapeSwagger::Rake::OapiTasks do
  module Api
    class Item < Grape::API
      version 'v1', using: :path

      namespace :item do
        get '/'
      end

      namespace :otherItem do
        get '/'
      end

      namespace :my_doc do
        get '/'
      end
    end

    class Base < Grape::API
      prefix :api
      mount Api::Item
      add_swagger_documentation add_version: true
    end

    class OneVersionByPath < Grape::API
      prefix :api
      version 'v1', using: :path
      get('/item') { {} }
      namespace :otherItem do
        get('/') { {} }
      end
      add_swagger_documentation format: :json
    end

    class TwoVersionsByPath < Grape::API
      prefix :api
      version 'v1', 'v2', using: :path
      get('/item') { {} }
      add_swagger_documentation format: :json
    end

    class TwoVersionsByHeader < Grape::API
      prefix :api
      version 'v1', 'v2', using: :header, vendor: 'acme'
      get('/item') { {} }
      add_swagger_documentation format: :json
    end

    class TwoDocumentedApisByHeader < Grape::API
      prefix :api
      %w[v1 v2].each do |api_version|
        mount(Class.new(Grape::API) do
          version api_version, using: :header, vendor: 'acme'
          get('/item') { {} }
          add_swagger_documentation format: :json
        end)
      end
    end
  end

  subject { described_class.new(Api::Base) }

  let(:api_class) { subject.send(:api_class) }
  let(:docs_url) { subject.send(:urls_for, api_class).first }

  describe '.new' do
    it 'accepts class name as a constant' do
      expect(described_class.new(Api::Base).send(:api_class)).to eq(Api::Base)
    end

    it 'accepts class name as a string' do
      expect(described_class.new('::Api::Base').send(:api_class)).to eq(Api::Base)
    end
  end

  describe '#make_request' do
    describe 'complete documentation' do
      before do
        subject.send(:make_request, docs_url)
      end

      describe 'not storing' do
        it 'has no error' do
          expect(subject.send(:error?)).to be false
        end

        it 'does not allow to save' do
          expect(subject.send(:save_to_file?)).to be false
        end

        it 'requests doc url' do
          expect(docs_url).to eql '/api/swagger_doc'
        end
      end

      describe 'store it' do
        before { ENV['store'] = 'true' }
        after { ENV.delete('store') }

        it 'allows to save' do
          expect(subject.send(:save_to_file?)).to be true
        end
      end
    end

    describe 'documentation for resource' do
      before do
        ENV['resource'] = resource
        subject.send(:make_request, docs_url)
      end

      let(:response) do
        JSON.parse(
          subject.send(:make_request, docs_url)
        )
      end

      after { ENV.delete('resource') }

      describe 'valid name' do
        let(:resource) { 'otherItem' }

        it 'has no error' do
          expect(subject.send(:error?)).to be false
        end

        it 'requests doc url' do
          expect(docs_url).to eql "/api/swagger_doc/#{resource}"
        end

        it 'has only one resource path' do
          expect(response['paths'].length).to eql 1
          expect(response['paths'].keys.first).to end_with resource
        end
      end

      describe 'wrong name' do
        let(:resource) { 'foo' }

        it 'has error' do
          expect(subject.send(:error?)).to be true
        end
      end

      describe 'empty name' do
        let(:resource) { nil }

        it 'has no error' do
          expect(subject.send(:error?)).to be false
        end

        it 'returns complete doc' do
          expect(response['paths'].length).to eql 3
        end
      end
    end

    describe 'call it' do
      before do
        subject.send(:make_request, docs_url)
      end
      specify do
        expect(subject).to respond_to :oapi
        expect(subject.oapi).to be_a String
        expect(subject.oapi).not_to be_empty
      end
    end
  end

  describe '#urls_for' do
    describe 'match only the path to mount_path' do
      it do
        expect(subject.send(:urls_for, api_class)).to match_array ['/api/swagger_doc']
      end
    end
  end

  describe '#file' do
    describe 'no store given' do
      it 'returns swagger_doc.json' do
        expect(File.basename(subject.send(:file, docs_url))).to eq 'swagger_doc.json'
      end
    end

    describe 'store given' do
      after { ENV.delete('store') }

      describe 'boolean true' do
        before { ENV['store'] = 'true' }

        it 'returns swagger_doc.json' do
          expect(File.basename(subject.send(:file, docs_url))).to eq 'swagger_doc.json'
        end
      end

      describe 'name given' do
        let(:name) { 'oapi_doc.json' }
        before { ENV['store'] = name }

        it 'returns the given name' do
          expect(File.basename(subject.send(:file, docs_url))).to eq 'oapi_doc.json'
        end
      end

      describe 'name given without .json' do
        before { ENV['store'] = 'oapi_doc' }

        it 'returns the given name with .json' do
          expect(File.basename(subject.send(:file, docs_url))).to eq 'oapi_doc.json'
        end
      end
    end

    describe 'api has one version by path' do
      subject { described_class.new(Api::OneVersionByPath) }

      before { ENV['store'] = 'true' }
      after { ENV.delete('store') }

      it 'returns swagger_doc_v1.json' do
        url = subject.send(:urls_for, Api::OneVersionByPath).first
        expect(File.basename(subject.send(:file, url))).to eq 'swagger_doc_v1.json'
      end
    end
  end

  describe '#urls_for with several versions' do
    it 'returns one url per version by path' do
      expect(subject.send(:urls_for, Api::TwoVersionsByPath))
        .to match_array ['/api/v1/swagger_doc', '/api/v2/swagger_doc']
    end

    it 'returns one url for header-versioned APIs that are documented separately' do
      expect(subject.send(:urls_for, Api::TwoDocumentedApisByHeader)).to eq ['/api/swagger_doc']
    end
  end

  describe 'rake oapi:fetch writes' do
    # runs the real task in a temporary directory and returns the file names it wrote
    def fetched_file_names(api, store:, resource: nil)
      original_application = Rake.application
      Dir.mktmpdir do |dir|
        Dir.chdir(dir) do
          Rake.application = Rake::Application.new
          Rake::Task.define_task(:environment)
          ENV['store'] = store
          ENV['resource'] = resource if resource
          described_class.new(api)
          Rake::Task['oapi:fetch'].invoke
          Dir.children(dir).sort
        end
      end
    ensure
      ENV.delete('store')
      ENV.delete('resource')
      Rake.application = original_application
    end

    it 'names an unversioned API swagger_doc.json for store=true' do
      expect(fetched_file_names(Api::Base, store: 'true')).to eq ['swagger_doc.json']
    end

    it 'keeps the given name for store=my_api.json' do
      expect(fetched_file_names(Api::Base, store: 'my_api.json')).to eq ['my_api.json']
    end

    it 'adds .json to a store name given without it' do
      expect(fetched_file_names(Api::Base, store: 'my_api')).to eq ['my_api.json']
    end

    it 'names a single version swagger_doc_v1.json' do
      expect(fetched_file_names(Api::OneVersionByPath, store: 'true')).to eq ['swagger_doc_v1.json']
    end

    it 'writes one file per version by path' do
      expect(fetched_file_names(Api::TwoVersionsByPath, store: 'my_api.json'))
        .to eq ['my_api_v1.json', 'my_api_v2.json']
    end

    it 'writes one file for header versions, which share one document' do
      expect(fetched_file_names(Api::TwoVersionsByHeader, store: 'true')).to eq ['swagger_doc.json']
    end

    describe 'with an ordinary route under the mount path' do
      around do |example|
        saved = GrapeSwagger::DocMethods.class_variables.to_h do |name|
          [name, GrapeSwagger::DocMethods.class_variable_get(name)]
        end
        example.run
      ensure
        # rubocop:disable-next Style/ClassVars
        saved.each { |name, value| GrapeSwagger::DocMethods.class_variable_set(name, value) }
      end

      let(:api_before) do
        Class.new(Grape::API) do
          get('/documents') { {} }
          get('/doc/private') { {} }
          add_swagger_documentation mount_path: '/doc', format: :json
        end
      end

      it 'writes only the documentation' do
        expect(fetched_file_names(api_before, store: 'true')).to eq ['swagger_doc.json']
      end
    end

    it 'puts the resource before the version' do
      expect(fetched_file_names(Api::OneVersionByPath, store: 'true', resource: 'otherItem'))
        .to eq ['swagger_doc_otherItem_v1.json']
    end
  end
end
