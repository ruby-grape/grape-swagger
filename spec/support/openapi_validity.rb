# frozen_string_literal: true

require 'json_schemer'

# `expect(doc).to be_valid_openapi('3.0' | '3.1')` validates a document (Hash or JSON string)
# against the OpenAPI meta-schemas bundled with json_schemer (JSONSchemer.openapi).
RSpec::Matchers.define :be_valid_openapi do |version|
  match do |doc|
    doc = JSON.parse(doc) if doc.is_a?(String)
    doc = JSON.parse(JSON.generate(doc))
    @version_ok = doc['openapi'].to_s.start_with?("#{version}.")
    @errors = JSONSchemer.openapi(doc).validate.map { |e| "#{e['data_pointer']}: #{e['type']} #{e['error']}" }
    @errors += dangling_refs(doc)
    @version_ok && @errors.empty?
  end

  # The meta-schema accepts any $ref string, so check that local references resolve inside the document.
  def dangling_refs(doc)
    refs_in(doc).uniq.reject { |ref| pointer_resolves?(doc, ref) }.map { |ref| "#{ref}: dangling $ref" }
  end

  def refs_in(node, found = [])
    case node
    when Hash then node.each { |k, v| k == '$ref' && v.is_a?(String) && v.start_with?('#/') ? found << v : refs_in(v, found) }
    when Array then node.each { |v| refs_in(v, found) }
    end
    found
  end

  def pointer_resolves?(doc, ref)
    node = doc
    ref.delete_prefix('#/').split('/').each do |token|
      key = token.gsub('~1', '/').gsub('~0', '~')
      return false unless node.is_a?(Hash) && node.key?(key)

      node = node[key]
    end
    true
  end

  failure_message do
    "expected a valid OpenAPI #{version} document#{' (openapi version mismatch)' unless @version_ok}, " \
      "got:\n  #{@errors.first(15).join("\n  ")}"
  end
end
