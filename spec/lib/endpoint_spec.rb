# frozen_string_literal: true

require 'spec_helper'

describe Grape::Endpoint do
  subject do
    if GrapeVersion.satisfy?('>= 4.0.0')
      # Grape >= 4.0 requires :http_methods and :api (the owner API class) when constructing an Endpoint.
      described_class.new(Grape::Util::InheritableSetting.new, path: '/', http_methods: :get, api: Class.new(Grape::API))
    else
      described_class.new(Grape::Util::InheritableSetting.new, path: '/', method: :get, for: Class.new(Grape::API))
    end
  end

  it 'uses the endpoint file predicate for both the media type and response schema' do
    route = OpenStruct.new(success: 'Download', request_method: 'GET', settings: {})
    allow(subject).to receive(:file_response?).with('Download').and_return(true)
    allow(subject).to receive(:codes).and_return([{ code: 200, model: 'Download' }])

    expect(subject.produces_object(route, :json)).to eq(['application/octet-stream'])
    expect(subject.response_object(route, {})[200]['schema']).to eq(type: 'file')
  end

  it 'uses the endpoint tag hook for untagged operations' do
    route = OpenStruct.new(request_method: 'GET', settings: {})
    allow(subject).to receive(:params_object)
    allow(subject).to receive(:response_object)
    allow(subject).to receive(:tag_object).with(route, '/pets').and_return(['Animals'])

    expect(subject.method_object(route, {}, '/pets').last[:tags]).to eq(['Animals'])
  end

  it 'uses the endpoint hidden predicate for routes and optional parameters' do
    route = OpenStruct.new(settings: {}, hidden: false)
    allow(subject).to receive(:evaluate_hidden).with(false, nil).and_return(true)

    expect(subject.send(:hidden?, route, {})).to be(true)
    expect(subject.send(:hidden_parameter?, { documentation: { hidden: false } }, nil)).to be(true)
  end

  describe '.content_types_for' do
    describe 'defined on target_class' do
      let(:own_json) { 'text/own-json' }
      let(:own_xml) { 'text/own-xml' }
      let(:content_types) do
        {
          own_json: own_json,
          own_xml: own_xml
        }
      end
      let(:target_class) { OpenStruct.new(content_types: content_types) }

      let(:object) { subject.content_types_for(target_class) }
      specify do
        expect(object).to eql [own_json, own_xml]
      end
    end

    describe 'not defined' do
      describe 'format given' do
        let(:format) { :json }
        let(:target_class) { OpenStruct.new(format: format) }
        let(:object) { subject.content_types_for(target_class) }
        specify do
          expect(object).to eql ['application/json']
        end

        describe 'format not given' do
          let(:target_class) { OpenStruct.new }
          let(:object) { subject.content_types_for(target_class) }

          specify do
            expect(object).to eql %w[application/xml application/json text/plain]
          end
        end
      end
    end
  end

  describe 'parse_request_params' do
    let(:subject) { GrapeSwagger::RequestParamParsers::Body }
    before do
      subject.parse(nil, params, {}, nil)
    end

    context 'when params do not contain an array' do
      let(:params) do
        [
          ['id', { required: true, type: 'String' }],
          ['description', { required: false, type: 'String' }]
        ]
      end

      let(:expected_params) do
        [
          ['id', { required: true, type: 'String' }],
          ['description', { required: false, type: 'String' }]
        ]
      end

      it 'parses params correctly' do
        expect(params).to eq expected_params
      end
    end

    context 'when params contain a simple array' do
      let(:params) do
        [
          ['id', { required: true, type: 'String' }],
          ['description', { required: false, type: 'String' }],
          ['stuffs', { required: true, type: 'Array[String]' }]
        ]
      end

      let(:expected_params) do
        [
          ['id', { required: true, type: 'String' }],
          ['description', { required: false, type: 'String' }],
          ['stuffs', { required: true, type: 'Array[String]', is_array: true }]
        ]
      end

      it 'parses params correctly and adds is_array to the array' do
        expect(params).to eq expected_params
      end
    end

    context 'when params contain a complex array' do
      let(:params) do
        [
          ['id', { required: true, type: 'String' }],
          ['description', { required: false, type: 'String' }],
          ['stuffs', { required: true, type: 'Array' }],
          ['stuffs[id]', { required: true, type: 'String' }]
        ]
      end

      let(:expected_params) do
        [
          ['id', { required: true, type: 'String' }],
          ['description', { required: false, type: 'String' }],
          ['stuffs', { required: true, type: 'Array', is_array: true }],
          ['stuffs[id]', { required: true, type: 'String' }]
        ]
      end

      it 'parses params correctly and adds is_array to the array and all elements' do
        expect(params).to eq expected_params
      end

      context 'when array params are not contiguous with parent array' do
        let(:params) do
          [
            ['id', { required: true, type: 'String' }],
            ['description', { required: false, type: 'String' }],
            ['stuffs', { required: true, type: 'Array' }],
            ['stuffs[owners]', { required: true, type: 'Array' }],
            ['stuffs[creators]', { required: true, type: 'Array' }],
            ['stuffs[owners][id]', { required: true, type: 'String' }],
            ['stuffs[creators][id]', { required: true, type: 'String' }],
            ['stuffs_and_things', { required: true, type: 'String' }]
          ]
        end

        let(:expected_params) do
          [
            ['id', { required: true, type: 'String' }],
            ['description', { required: false, type: 'String' }],
            ['stuffs', { required: true, type: 'Array', is_array: true }],
            ['stuffs[owners]', { required: true, type: 'Array', is_array: true }],
            ['stuffs[creators]', { required: true, type: 'Array', is_array: true }],
            ['stuffs[owners][id]', { required: true, type: 'String' }],
            ['stuffs[creators][id]', { required: true, type: 'String' }],
            ['stuffs_and_things', { required: true, type: 'String' }]
          ]
        end

        it 'parses params correctly and adds is_array to the array and all elements' do
          expect(params).to eq expected_params
        end
      end
    end
  end
end
