# frozen_string_literal: true

# A binary-body operation with no response (UploadDirectUpload's 204) must
# still send its body. The void emitter once had no binary branch, so it fell
# through to a bare `http_put(path)` and the file never reached the wire.

require "test_helper"
require_relative "../../scripts/generate-services"

class GenerateServicesVoidBinaryTest < Minitest::Test
  def setup
    @generator = ServiceGenerator.allocate
  end

  def emit(query_params: [])
    op = {
      http_method: "PUT", operation_id: "UploadDirectUpload", has_multipart_body: false,
      has_binary_body: true, has_body: false, query_params: query_params
    }
    @generator.send(:generate_void_method_body, op, '"/attachments/direct_uploads/#{path_segment(attachable_sgid)}"')
      .join("\n")
  end

  def test_void_binary_operation_sends_its_data_raw
    emitted = emit

    assert_match(/http_put_raw\(/, emitted)
    assert_match(/body: data, content_type: content_type/, emitted)
    assert_match(/operation: "UploadDirectUpload", request_options: request_options\)/, emitted)
    assert_no_match(/\.json\(/, emitted, "a void operation decodes no body")
  end

  def test_void_binary_operation_embeds_its_query
    emitted = emit(query_params: [ { name: "name", required: true } ])

    assert_match(/\?\#\{URI\.encode_www_form\(compact_query_params\(name: name\)\)\}"/, emitted)
  end
end
