# frozen_string_literal: true

module GrapeSwagger
  module DocMethods
    class ProducesConsumes
      class << self
        # content_types: the types declared with Grape's `content_type`, which win over the defaults
        def call(*args, content_types: {})
          return ['application/json'] unless args.flatten.present?

          args.flatten.map { |x| content_types[x] || GrapeSwagger::CONTENT_TYPE_DEFAULTS[x] || x }.uniq
        end
      end
    end
  end
end
