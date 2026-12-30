# frozen_string_literal: true

require 'rake'
require 'rake/tasklib'
require 'rack/test'

module GrapeSwagger
  module Rake
    class OapiTasks < ::Rake::TaskLib
      include Rack::Test::Methods

      attr_reader :oapi

      DocTarget = Struct.new(:url, :version)
      private_constant :DocTarget

      def initialize(api_class)
        super()

        if api_class.is_a? String
          @api_class_name = api_class
        else
          @api_class = api_class
        end

        define_tasks
      end

      private

      def api_class
        @api_class ||= @api_class_name.constantize
      end

      def define_tasks
        namespace :oapi do
          fetch
          validate
        end
      end

      # tasks
      #
      # get swagger/OpenAPI documentation
      def fetch
        desc 'generates OpenApi documentation …
          params (usage: key=value):
          store    – save as JSON file, default: false            (optional)
          resource - if given only for that it would be generated (optional)'
        task fetch: :environment do
          # :nocov:
          doc_targets(api_class).each do |target|
            make_request(target.url)

            save_to_file? ? File.write(file(target.url, target.version), @oapi) : $stdout.print(@oapi)
          end

          # :nocov:
        end
      end

      # validates swagger/OpenAPI documentation
      def validate
        desc 'validates the generated OpenApi file …
          params (usage: key=value):
          resource - if given only for that it would be generated (optional)'
        task validate: :environment do
          # :nocov:
          ENV.store('store', 'true')
          ::Rake::Task['oapi:fetch'].invoke
          exit if error?

          doc_targets(api_class).each do |target|
            @output = system "swagger-cli validate #{file(target.url, target.version)}"

            FileUtils.rm(
              file(target.url, target.version)
            )
          end

          $stdout.puts 'install swagger-cli with `npm install swagger-cli -g`' if @output.nil?
          # :nocov:
        end
      end

      # helper methods
      #
      # rubocop:disable-next Style/StringConcatenation
      def make_request(url)
        get url

        @oapi = JSON.pretty_generate(
          JSON.parse(last_response.body, symbolize_names: true)
        ) + "\n"
      end

      def urls_for(api_class)
        doc_targets(api_class).map(&:url)
      end

      # one target per doc URL; the mount path must end the route, so /documents is not a doc route
      def doc_targets(api_class)
        mount_path = Regexp.escape(GrapeSwagger::DocMethods.class_variable_get(:@@mount_path))

        api_class.routes
                 .select { |route| route.path.match?(%r{#{mount_path}(\(\.:?\w+\))?\z}) }
                 .flat_map { |route| targets_for(route) }
                 .uniq
      end

      # the version is part of the URL only for path versioning; other strategies serve one document
      def targets_for(route)
        versions = route.path.include?(':version') ? Array(route.version) : []
        versions = [nil] if versions.empty?

        versions.map do |version|
          url = [format_path(route.path, version), ENV.fetch('resource', nil)].join('/').chomp('/')
          DocTarget.new(url, version)
        end
      end

      def format_path(path, version)
        path = path.sub(/\(\.\w+\)$/, '').sub(/\(\.:\w+\)$/, '')
        version ? path.sub(':version', version.to_s) : path
      end

      def save_to_file?
        ENV.fetch('store', nil).present? && !error?
      end

      def error?
        JSON.parse(@oapi).keys.first == 'error'
      end

      # file_name[_RESOURCE][_API_VERSION].json, file_name is swagger_doc unless store=name is given
      def file(url, version = version_for(url))
        store = ENV.fetch('store', nil)
        base = store.blank? || store == 'true' ? 'swagger_doc' : store.delete_suffix('.json')

        name = [base, ENV.fetch('resource', nil), version].select(&:present?).join('_')

        File.join(Dir.getwd, "#{name}.json")
      end

      def version_for(url)
        doc_targets(api_class).find { |target| target.url == url }&.version
      end

      def app
        api_class.new
      end
    end
  end
end
