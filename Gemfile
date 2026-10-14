# frozen_string_literal: true

source 'https://rubygems.org'

gemspec

grape_version = ENV.fetch('GRAPE_VERSION', nil)

# gem 'grape', git: 'https://github.com/ruby-grape/grape'
gem 'grape', case grape_version
             when nil
               '< 5.0'
             when 'HEAD'
               { git: 'https://github.com/ruby-grape/grape' }
             else
               grape_version
             end

gem ENV.fetch('MODEL_PARSER', nil) if ENV.key?('MODEL_PARSER')

group :development, :test do
  gem 'bundler'
  gem 'grape-entity'
  gem 'json_schemer', '~> 2.5' # validates generated OpenAPI 3.x documents against its bundled meta-schemas
  gem 'pry', platforms: [:mri]
  gem 'pry-byebug', platforms: [:mri]

  if grape_version.nil? || grape_version == 'HEAD' || Gem::Version.new(grape_version) >= Gem::Version.new('2.0.0')
    gem 'rack', '>= 3.0'
  else
    gem 'activesupport', '< 7.2'
    gem 'rack', '< 3.0'
  end

  gem 'cgi'
  # ActiveSupport's Object#to_json calls JSON.generate(quirks_mode: true), a keyword
  # json 3.0 dropped support for. Fixed in activesupport 8.1, which requires Ruby >= 3.2,
  # so older Rubies still need json pinned below 3.0.
  gem 'json', '< 3.0' if Gem::Version.new(RUBY_VERSION) < Gem::Version.new('3.2.0')
  gem 'multi_json'
  gem 'rack-cors'
  gem 'rack-test'
  gem 'rake'
  gem 'rdoc'
  gem 'rspec', '~> 3.9'
  gem 'rubocop', '~> 1.50', require: false

  unless ENV['MODEL_PARSER'] == 'grape-swagger-entity'
    gem 'grape-swagger-entity', git: 'https://github.com/ruby-grape/grape-swagger-entity'
  end

  # Conditionally load 'ostruct' only if Ruby >= 3.5.0
  gem 'ostruct' if Gem::Version.new(RUBY_VERSION) >= Gem::Version.new('3.5.0')
end

group :test do
  gem 'danger', require: false
  gem 'danger-changelog', require: false
  gem 'danger-pr-comment', require: false
  gem 'danger-toc', require: false
  gem 'git', '< 7', require: false
  gem 'simplecov', require: false
  gem 'super_diff', require: false
end

# ruby-gem-release requires Ruby 3.3+; older CI Rubies and contributors on Ruby 3.1 or 3.2 skip it.
if Gem::Version.new(RUBY_VERSION) >= Gem::Version.new('3.3.0')
  gem 'commonmarker', '~> 3.0', require: false
  gem 'ruby-gem-release', '0.9.0', require: false
end
