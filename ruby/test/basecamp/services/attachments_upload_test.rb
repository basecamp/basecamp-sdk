# frozen_string_literal: true

# The attachments upload composite (SPEC §18 "Attachment Uploads"): a create,
# then the bytes PUT to the sgid route on the client's own origin.

require "test_helper"
require "stringio"
require "tempfile"

class AttachmentsUploadTest < Minitest::Test
  include TestHelper

  SGID = "BAh7CEkiCGdpZAY6BkVUSSIrZ2lkOi8vYmMzL0F0dGFjaG1lbnQvMTA0NjYyODUxMw--f4fec6f98ff48e45ceb144416a3a68234452a864"
  CREATE_URL = "https://3.basecampapi.com/12345/attachments/direct_uploads.json"
  PUT_URL = "https://3.basecampapi.com/12345/attachments/direct_uploads/#{SGID}.json".freeze

  def setup
    @account = create_account_client(account_id: "12345")
  end

  # The create's whole answer, as bc3 sends it to a browser too.
  def created(overrides = {})
    {
      "id" => 1_046_628_513,
      "attachable_sgid" => SGID,
      "filename" => "logo.png",
      "content_type" => "image/png",
      "byte_size" => 12,
      "created_at" => nil,
      "updated_at" => nil,
      "processed_at" => nil,
      "image_representation_id" => nil,
      "metadata" => {},
      "signed_id" => SGID,
      "url" => "https://3.basecampapi.com/12345/blobs/#{SGID}/previews/full",
      "caption" => nil,
      "previewable" => true,
      "preview_status_url" => "https://3.basecampapi.com/12345/attachments/#{SGID}.json",
      "direct_upload" => {
        "url" => "https://uploads.example.com/elsewhere/#{SGID}",
        "headers" => { "Content-type" => "image/png" }
      }
    }.merge(overrides)
  end

  def stub_create(body = created)
    stub_request(:post, CREATE_URL)
      .to_return(status: 200, body: body.to_json, headers: { "Content-Type" => "application/json" })
  end

  def test_upload_creates_then_puts_the_bytes_to_the_sgid_route
    create = stub_create
    put = stub_request(:put, PUT_URL)
      .with(body: "hello upload", headers: { "Content-Type" => "image/png" })
      .to_return(status: 204)

    result = @account.attachments.upload("hello upload", filename: "logo.png", content_type: "image/png")

    assert_requested create, times: 1
    assert_requested put, times: 1
    assert_requested(:post, CREATE_URL) do |req|
      JSON.parse(req.body) == { "blob" => { "filename" => "logo.png", "byte_size" => 12, "content_type" => "image/png" } }
    end
    assert_equal SGID, result.attachable_sgid
    assert_equal "logo.png", result.filename
    assert_equal "image/png", result.content_type
    assert_equal 12, result.byte_size
    assert_equal true, result.previewable
    assert_equal "https://3.basecampapi.com/12345/attachments/#{SGID}.json", result.preview_status_url
  end

  def test_upload_never_follows_direct_upload_url
    stub_create
    stub_request(:put, PUT_URL).to_return(status: 204)
    # WebMock refuses any request it has no stub for, so a PUT to the foreign
    # host would raise; asserting zero requests there makes it explicit.
    @account.attachments.upload("hello upload", filename: "logo.png")

    assert_not_requested :put, %r{\Ahttps://uploads\.example\.com/}
    assert_requested :put, PUT_URL, times: 1
  end

  def test_upload_falls_back_to_what_the_caller_sent
    stub_create(created.except("filename", "content_type", "byte_size", "previewable", "preview_status_url"))
    stub_request(:put, PUT_URL).to_return(status: 204)

    result = @account.attachments.upload("abc", filename: "notes.txt")

    assert_equal "notes.txt", result.filename
    assert_equal "text/plain", result.content_type
    assert_equal 3, result.byte_size
    assert_nil result.previewable
    assert_nil result.preview_status_url
  end

  def test_upload_from_a_path_takes_name_size_and_type_from_the_file
    Tempfile.create([ "report", ".pdf" ]) do |file|
      file.binmode
      file.write("%PDF-1.7 body")
      file.flush
      stub_create(created.except("filename", "content_type", "byte_size"))
      put = stub_request(:put, PUT_URL)
        .with(body: "%PDF-1.7 body", headers: { "Content-Type" => "application/pdf" })
        .to_return(status: 204)

      result = @account.attachments.upload(Pathname.new(file.path))

      assert_requested(:post, CREATE_URL) do |req|
        JSON.parse(req.body)["blob"] == {
          "filename" => File.basename(file.path), "byte_size" => 13, "content_type" => "application/pdf"
        }
      end
      assert_requested put, times: 1
      assert_equal File.basename(file.path), result.filename
    end
  end

  def test_unknown_extension_is_octet_stream
    stub_create
    stub_request(:put, PUT_URL).to_return(status: 204)

    @account.attachments.upload("x", filename: "blob.zzz")

    assert_requested(:post, CREATE_URL) do |req|
      JSON.parse(req.body).dig("blob", "content_type") == "application/octet-stream"
    end
  end

  def test_stream_with_explicit_size_uploads
    stub_create
    put = stub_request(:put, PUT_URL).with(body: "hello upload").to_return(status: 204)

    @account.attachments.upload(StringIO.new("hello upload"), filename: "logo.png", byte_size: 12)

    assert_requested put, times: 1
  end

  def test_stream_without_size_is_a_usage_error_before_any_request
    error = assert_raises(Basecamp::UsageError) do
      @account.attachments.upload(StringIO.new("hello upload"), filename: "logo.png")
    end

    assert_equal "usage", error.code
    assert_not_requested :any, %r{\Ahttps://3\.basecampapi\.com/}
  end

  def test_byte_size_disagreeing_with_bytes_is_a_usage_error_before_any_request
    [ nil, ->(_sent, _total) { } ].each do |progress|
      error = assert_raises(Basecamp::UsageError) do
        @account.attachments.upload("hello upload", filename: "logo.png", byte_size: 99, on_progress: progress)
      end
      assert_match(/byte_size 99/, error.message)
    end
    assert_not_requested :any, %r{\Ahttps://3\.basecampapi\.com/}
  end

  def test_byte_size_disagreeing_with_a_file_is_a_usage_error_before_any_request
    Tempfile.create([ "report", ".pdf" ]) do |file|
      file.binmode
      file.write("%PDF-1.7 body")
      file.flush
      [ nil, ->(_sent, _total) { } ].each do |progress|
        assert_raises(Basecamp::UsageError) do
          @account.attachments.upload(Pathname.new(file.path), byte_size: 12, on_progress: progress)
        end
        assert_raises(Basecamp::UsageError) do
          File.open(file.path, "rb") { |io| @account.attachments.upload(io, byte_size: 14, on_progress: progress) }
        end
      end
    end
    assert_not_requested :any, %r{\Ahttps://3\.basecampapi\.com/}
  end

  def test_byte_size_disagreeing_with_a_sized_request_body_is_a_usage_error_before_any_request
    body = Basecamp::RequestBody.stream(length: 12) { StringIO.new("hello upload") }
    [ nil, ->(_sent, _total) { } ].each do |progress|
      assert_raises(Basecamp::UsageError) do
        @account.attachments.upload(body, filename: "logo.png", byte_size: 11, on_progress: progress)
      end
    end
    assert_not_requested :any, %r{\Ahttps://3\.basecampapi\.com/}
  end

  def test_matching_byte_size_and_unsized_request_body_upload
    stub_create
    put = stub_request(:put, PUT_URL).with(body: "hello upload").to_return(status: 204)

    @account.attachments.upload("hello upload", filename: "logo.png", byte_size: 12)
    @account.attachments.upload(Basecamp::RequestBody.stream { StringIO.new("hello upload") },
      filename: "logo.png", byte_size: 12)

    assert_requested put, times: 2
  end

  def test_bytes_without_filename_is_a_usage_error_before_any_request
    assert_raises(Basecamp::UsageError) { @account.attachments.upload("hello upload") }
    assert_not_requested :any, %r{\Ahttps://3\.basecampapi\.com/}
  end

  def test_progress_reports_completion
    stub_create
    stub_request(:put, PUT_URL).to_return(status: 204)
    calls = []

    @account.attachments.upload("hello upload", filename: "logo.png", on_progress: ->(sent, total) { calls << [ sent, total ] })

    assert_not_empty calls
    assert_equal [ 12, 12 ], calls.last
  end

  def test_request_body_keeps_its_own_progress_and_content_type
    Tempfile.create([ "custom", ".bin" ]) do |file|
      file.binmode
      file.write("custom bytes")
      file.flush
      stub_create
      put = stub_request(:put, PUT_URL)
        .with(body: "custom bytes", headers: { "Content-Type" => "application/vnd.custom" })
        .to_return(status: 204)
      calls = []
      body = Basecamp::RequestBody.file(file.path, content_type: "application/vnd.custom",
        on_progress: ->(sent, total) { calls << [ sent, total ] })

      @account.attachments.upload(body)

      assert_requested(:post, CREATE_URL) do |req|
        JSON.parse(req.body).dig("blob", "content_type") == "application/vnd.custom"
      end
      assert_requested put, times: 1
      assert_equal [ 12, 12 ], calls.last
    end
  end

  def test_arguments_override_the_request_bodys_progress_and_content_type
    stub_create
    put = stub_request(:put, PUT_URL).with(headers: { "Content-Type" => "image/png" }).to_return(status: 204)
    body_calls = []
    arg_calls = []
    body = Basecamp::RequestBody.bytes("hello upload", content_type: "application/vnd.custom",
      on_progress: ->(sent, total) { body_calls << [ sent, total ] })

    @account.attachments.upload(body, filename: "logo.png", content_type: "image/png",
      on_progress: ->(sent, total) { arg_calls << [ sent, total ] })

    assert_requested put, times: 1
    assert_equal [ 12, 12 ], arg_calls.last
    assert_empty body_calls
  end

  def test_zero_byte_upload_reports_progress_once
    stub_create(created("byte_size" => 0))
    put = stub_request(:put, PUT_URL).to_return(status: 204)
    calls = []

    @account.attachments.upload("", filename: "empty.txt", on_progress: ->(sent, total) { calls << [ sent, total ] })

    assert_requested put, times: 1
    assert_equal [ [ 0, 0 ] ], calls
  end

  def test_request_options_reach_both_requests
    stub_create
    stub_request(:put, PUT_URL).to_return(status: 204)
    options = Basecamp::RequestOptions.new(headers: { "X-Trace" => "t1" })

    @account.attachments.upload("hello upload", filename: "logo.png", request_options: options)

    assert_requested :post, CREATE_URL, headers: { "X-Trace" => "t1" }
    assert_requested :put, PUT_URL, headers: { "X-Trace" => "t1" }
  end

  def test_a_non_string_or_empty_sgid_is_an_api_error_before_the_put
    [ 123, "" ].each do |sgid|
      WebMock.reset!
      create = stub_create(created("attachable_sgid" => sgid))
      put = stub_request(:put, %r{\Ahttps://3\.basecampapi\.com/12345/attachments/direct_uploads/}).to_return(status: 204)

      error = assert_raises(Basecamp::ApiError) do
        @account.attachments.upload("hello upload", filename: "logo.png")
      end

      assert_equal "api_error", error.code
      assert_requested create, times: 1
      assert_not_requested put
    end
  end

  def fast_retry_account
    create_account_client(config: Basecamp::Config.new(base_url: BASE_URL, timeout: 5, max_retries: 3,
      base_delay: 0.001, max_jitter: 0.0))
  end

  # Ruby sends the upload PUT once (SPEC §18): a 503 is raised, and the caller
  # resends with upload_direct_upload and the error's pending_upload, whose
  # Content-MD5 lets the server answer 204 for the same bytes.
  def test_a_503_put_is_raised_after_one_put
    stub_create
    stub_request(:put, PUT_URL).to_return({ status: 503 }, { status: 204 })

    error = assert_raises(Basecamp::ApiError) do
      fast_retry_account.attachments.upload("hello upload", filename: "logo.png")
    end

    assert_equal 503, error.http_status
    assert_requested :post, CREATE_URL, times: 1
    assert_requested :put, PUT_URL, times: 1
  end

  def test_a_503_put_of_a_pipe_is_raised_after_one_put_and_leaves_the_pipe_open
    stub_create
    stub_request(:put, PUT_URL).to_return({ status: 503 }, { status: 204 })
    reader, writer = IO.pipe
    writer.write("hello upload")
    writer.close

    error = assert_raises(Basecamp::ApiError) do
      fast_retry_account.attachments.upload(reader, filename: "logo.png", byte_size: 12)
    end

    assert_equal 503, error.http_status
    assert_requested :put, PUT_URL, times: 1
    assert_not reader.closed?
  ensure
    reader&.close
  end

  def test_a_raw_post_is_sent_once
    post = stub_request(:post, %r{\Ahttps://3\.basecampapi\.com/12345/attachments\.json})
      .to_return({ status: 503 }, { status: 200, body: "{}" })

    assert_raises(Basecamp::ApiError) do
      fast_retry_account.attachments.create(data: "hello", content_type: "text/plain", name: "a.txt")
    end

    assert_requested post, times: 1
  end

  def test_storage_limit_on_create_gets_its_hint_and_no_put_follows
    stub_request(:post, CREATE_URL).to_return(status: 507)

    error = assert_raises(Basecamp::LimitExceededError) do
      @account.attachments.upload("hello upload", filename: "logo.png")
    end

    assert_equal "limit_exceeded", error.code
    assert_equal 507, error.http_status
    assert_equal Basecamp::Services::AttachmentsExtensions::STORAGE_LIMIT_HINT, error.hint
    assert_equal "The account has reached its storage limit. Free up space or upgrade before uploading.", error.hint
    assert_not_requested :put, PUT_URL
  end

  def test_not_found_on_put_gets_its_hint
    stub_create
    stub_request(:put, PUT_URL).to_return(status: 404)

    error = assert_raises(Basecamp::NotFoundError) do
      @account.attachments.upload("hello upload", filename: "logo.png")
    end

    assert_equal "not_found", error.code
    assert_equal "This direct upload can't take a file: its 24 hours to upload have passed, or it no longer exists. " \
      "Start a new upload.", error.hint
  end

  def test_forbidden_on_put_gets_its_hint
    stub_create
    stub_request(:put, PUT_URL).to_return(status: 403)

    error = assert_raises(Basecamp::ForbiddenError) do
      @account.attachments.upload("hello upload", filename: "logo.png")
    end

    assert_equal "forbidden", error.code
    assert_equal "This direct upload already holds a file, or you can't upload to it. Start a new upload.",
      error.hint
  end

  def test_a_hint_the_server_sent_is_kept
    stub_create
    stub_request(:put, PUT_URL)
      .to_return(status: 404, body: { error: "Gone", error_description: "Server says so" }.to_json,
        headers: { "Content-Type" => "application/json" })

    error = assert_raises(Basecamp::NotFoundError) do
      @account.attachments.upload("hello upload", filename: "logo.png")
    end

    assert_equal "Server says so", error.hint
  end

  HELLO_MD5 = "u5DT3gEmPtJ7lZyy7/An+Q=="

  def put_md5s
    md5s = []
    WebMock::RequestRegistry.instance.requested_signatures.hash.each do |signature, count|
      next unless signature.method == :put

      value = signature.headers&.find { |name, _| name.casecmp?("content-md5") }&.last
      count.times { md5s << value }
    end
    md5s
  end

  def create_md5s
    md5s = []
    WebMock::RequestRegistry.instance.requested_signatures.hash.each_key do |signature|
      next unless signature.method == :post

      md5s << signature.headers&.find { |name, _| name.casecmp?("content-md5") }&.last
    end
    md5s
  end

  def test_the_put_carries_the_bytes_content_md5_and_the_create_none
    stub_create
    stub_request(:put, PUT_URL).to_return(status: 204)

    @account.attachments.upload("hello upload", filename: "logo.png")

    assert_equal [ HELLO_MD5 ], put_md5s
    assert_equal [ nil ], create_md5s
  end

  def test_each_rereadable_source_is_hashed
    Tempfile.create([ "logo", ".png" ]) do |file|
      file.binmode
      file.write("hello upload")
      file.flush
      opens = 0
      factory = Basecamp::RequestBody.stream(length: 12) do
        opens += 1
        StringIO.new("hello upload")
      end
      at_five = StringIO.new("xxxxxhello upload")
      at_five.seek(5)
      sources = {
        "pathname" => -> { @account.attachments.upload(Pathname.new(file.path)) },
        "file body" => -> { @account.attachments.upload(Basecamp::RequestBody.file(file.path)) },
        "File" => -> { File.open(file.path, "rb") { |io| @account.attachments.upload(io) } },
        "StringIO" => -> { @account.attachments.upload(StringIO.new("hello upload"), filename: "a.png", byte_size: 12) },
        "IO from its position" => -> { @account.attachments.upload(at_five, filename: "a.png", byte_size: 12) },
        "stream factory" => -> { @account.attachments.upload(factory, filename: "a.png") }
      }
      sources.each do |kind, call|
        WebMock.reset!
        stub_create
        put = stub_request(:put, PUT_URL).with(body: "hello upload").to_return(status: 204)

        call.call

        assert_requested put, times: 1
        assert_equal [ HELLO_MD5 ], put_md5s, kind
      end
      # Once to hash, once to send.
      assert_equal 2, opens
    end
  end

  def test_a_pipe_is_sent_once_without_content_md5
    stub_create
    put = stub_request(:put, PUT_URL).with(body: "hello upload").to_return(status: 204)
    reader, writer = IO.pipe
    writer.write("hello upload")
    writer.close

    @account.attachments.upload(reader, filename: "logo.png", byte_size: 12)

    assert_requested put, times: 1
    assert_equal [ nil ], put_md5s
  ensure
    reader&.close
  end

  def test_hashing_reports_no_progress
    stub_create
    stub_request(:put, PUT_URL).to_return(status: 204)
    calls = []
    body = Basecamp::RequestBody.stream(length: 12) { StringIO.new("hello upload") }

    @account.attachments.upload(body, filename: "logo.png", on_progress: ->(sent, total) { calls << [ sent, total ] })

    assert_equal [ [ 12, 12 ] ], calls
  end

  def test_an_unreadable_source_fails_before_the_create
    body = Basecamp::RequestBody.stream(length: 12) { raise IOError, "gone" }

    assert_raises(IOError) { @account.attachments.upload(body, filename: "logo.png") }
    assert_not_requested :any, %r{\Ahttps://3\.basecampapi\.com/}
  end

  def test_a_callers_content_md5_is_replaced_on_the_put_and_their_options_are_untouched
    stub_create
    stub_request(:put, PUT_URL).to_return(status: 204)
    configure = ->(_req) { }
    options = Basecamp::RequestOptions.new(values: { probe: 1 }, headers: { "content-MD5" => "wrong", "X-Trace" => "t1" },
      configure: configure)
    headers_before = options.headers.dup

    @account.attachments.upload("hello upload", filename: "logo.png", request_options: options)

    assert_equal [ HELLO_MD5 ], put_md5s
    assert_requested :put, PUT_URL, headers: { "X-Trace" => "t1" }
    # The create gets the caller's options as given.
    assert_equal [ "wrong" ], create_md5s
    assert_equal headers_before, options.headers
    assert_equal({ probe: 1 }, options.values)
    assert_same configure, options.configure
  end

  def test_a_failed_put_carries_what_a_resend_needs
    stub_create
    stub_request(:put, PUT_URL).to_return({ status: 503 }, { status: 204 })
    options = Basecamp::RequestOptions.new(headers: { "X-Trace" => "t1" })

    error = assert_raises(Basecamp::ApiError) do
      fast_retry_account.attachments.upload("hello upload", filename: "logo.png", content_type: "image/png",
        request_options: options)
    end
    pending = error.pending_upload

    assert_equal SGID, pending.attachable_sgid
    assert_equal "image/png", pending.content_type
    assert_equal HELLO_MD5, pending.content_md5
    @account.attachments.upload_direct_upload(attachable_sgid: pending.attachable_sgid, data: "hello upload",
      content_type: pending.content_type, request_options: pending.request_options(options))
    assert_equal [ HELLO_MD5, HELLO_MD5 ], put_md5s
    assert_requested :put, PUT_URL, headers: { "X-Trace" => "t1" }, times: 2
  end

  def test_a_failed_put_of_a_pipe_carries_no_content_md5
    stub_create
    stub_request(:put, PUT_URL).to_return(status: 503)
    reader, writer = IO.pipe
    writer.write("hello upload")
    writer.close

    error = assert_raises(Basecamp::ApiError) do
      fast_retry_account.attachments.upload(reader, filename: "logo.png", byte_size: 12)
    end

    assert_nil error.pending_upload.content_md5
    options = Basecamp::RequestOptions.new(headers: { "X-Trace" => "t1" })
    assert_same options, error.pending_upload.request_options(options)
  ensure
    reader&.close
  end

  def test_a_create_error_carries_no_pending_upload
    stub_request(:post, CREATE_URL).to_return(status: 507)

    error = assert_raises(Basecamp::LimitExceededError) do
      @account.attachments.upload("hello upload", filename: "logo.png")
    end

    assert_nil error.pending_upload
  end

  def test_an_empty_filename_or_bad_byte_size_is_a_usage_error_before_any_request
    assert_raises(Basecamp::UsageError) { @account.attachments.upload("hello upload", filename: "") }
    [ -1, 1.5, "12" ].each do |size|
      assert_raises(Basecamp::UsageError) do
        @account.attachments.upload(StringIO.new("hello upload"), filename: "logo.png", byte_size: size)
      end
    end
    assert_not_requested :any, %r{\Ahttps://3\.basecampapi\.com/}
  end

  class RefreshCounter
    include Basecamp::TokenProvider

    attr_reader :refresh_count

    def initialize
      @refresh_count = 0
    end

    def access_token = "token"
    def refreshable? = true

    def refresh
      @refresh_count += 1
      true
    end
  end

  # SPEC §4: one refresh per call. A 401 on the replay is raised without
  # refreshing again, which would spend a rotation nothing uses.
  def test_a_401_on_the_put_replay_refreshes_once
    stub_create
    stub_request(:put, PUT_URL).to_return(status: 401)
    provider = RefreshCounter.new
    account = create_account_client(token_provider: provider)

    assert_raises(Basecamp::AuthError) { account.attachments.upload("hello upload", filename: "logo.png") }

    assert_requested :put, PUT_URL, times: 2
    assert_equal 1, provider.refresh_count
  end

  # Hands back the planned chunk sizes in turn, then the rest at whatever
  # size is asked, so the digest sees the input split where the plan says.
  class ChunkedReader
    def initialize(data, sizes)
      @io = StringIO.new(data)
      @sizes = sizes.dup
    end

    def read(length = nil)
      @io.read(@sizes.empty? ? length : @sizes.shift)
    end
  end

  def vector_cases
    path = File.expand_path("../../../../conformance/vectors/content-md5.json", __dir__)
    JSON.parse(File.read(path, encoding: "UTF-8")).fetch("cases").map do |c|
      input = c.key?("repeat") ? c["repeat"]["byte"] * c["repeat"]["count"] : c["utf8"].b
      [ c["name"], input.b, c["contentMD5"] ]
    end
  end

  def test_content_md5_vectors_whole_byte_by_byte_and_uneven
    cases = vector_cases
    assert_operator cases.size, :>=, 20
    content_md5 = Basecamp::Services::AttachmentsExtensions.method(:content_md5)
    cases.each do |name, input, expected|
      assert_equal expected, content_md5.call(StringIO.new(input)), "#{name}: whole"
      assert_equal expected, content_md5.call(ChunkedReader.new(input, [ 1 ] * input.bytesize)), "#{name}: bytewise" \
        if input.bytesize <= 65_536
      assert_equal expected, content_md5.call(ChunkedReader.new(input, [ 7, 64 ])), "#{name}: 7, 64, rest"
    end
  end

  # A file bigger than one read is hashed chunk by chunk, not read whole.
  def test_a_file_larger_than_one_chunk_is_hashed_as_the_vector_says
    _, input, expected = vector_cases.find { |name, _, _| name == "1000003 x \"a\"" }
    Tempfile.create([ "big", ".bin" ]) do |file|
      file.binmode
      file.write(input)
      file.flush
      stub_create(created("byte_size" => input.bytesize))
      stub_request(:put, PUT_URL).to_return(status: 204)

      @account.attachments.upload(Pathname.new(file.path))

      assert_operator input.bytesize, :>, Basecamp::Services::AttachmentsExtensions::MD5_CHUNK_SIZE
      assert_equal [ expected ], put_md5s
    end
  end

  def test_rich_text_tag_without_caption
    attachment = Basecamp::UploadedAttachment.new(attachable_sgid: "abc--123", filename: "a.png",
      content_type: "image/png", byte_size: 1, previewable: nil, preview_status_url: nil)

    assert_equal %(<bc-attachment sgid="abc--123"></bc-attachment>), attachment.rich_text_tag
  end

  def test_rich_text_tag_escapes_caption_and_sgid
    attachment = Basecamp::UploadedAttachment.new(attachable_sgid: %(a"b), filename: "a.png",
      content_type: "image/png", byte_size: 1, previewable: nil, preview_status_url: nil)

    assert_equal %(<bc-attachment sgid="a&quot;b" caption="Tom &amp; Jerry &lt;3 &quot;cats&quot; &#39;n&#39; &gt;"></bc-attachment>),
      attachment.rich_text_tag(%(Tom & Jerry <3 "cats" 'n' >))
  end

  class RefreshingProvider
    attr_reader :refresh_count

    def initialize
      @refresh_count = 0
    end

    def access_token
      "token-#{@refresh_count}"
    end

    def refreshable?
      true
    end

    def refresh
      @refresh_count += 1
      true
    end
  end

  def test_a_401_put_of_a_pipe_is_auth_and_spends_no_refresh_on_a_replay_it_cannot_make
    stub_create
    stub_request(:put, PUT_URL).to_return({ status: 401 }, { status: 204 })
    provider = RefreshingProvider.new
    reader, writer = IO.pipe
    writer.write("hello upload")
    writer.close

    assert_raises(Basecamp::AuthError) do
      create_account_client(account_id: "12345", token_provider: provider)
        .attachments.upload(reader, filename: "logo.png", byte_size: 12)
    end

    assert_requested :put, PUT_URL, times: 1
    assert_equal 0, provider.refresh_count
  ensure
    reader&.close
  end

  def test_a_401_put_of_rereadable_bytes_still_refreshes_and_replays
    stub_create
    stub_request(:put, PUT_URL).to_return({ status: 401 }, { status: 204 })
    provider = RefreshingProvider.new

    create_account_client(account_id: "12345", token_provider: provider)
      .attachments.upload("hello upload", filename: "logo.png")

    assert_requested :put, PUT_URL, times: 2
    assert_equal 1, provider.refresh_count
    assert_requested :put, PUT_URL, times: 1, body: "hello upload", headers: { "Authorization" => "Bearer token-1" }
  end

  def test_a_create_answer_that_is_not_an_object_is_an_api_error_before_any_put
    put = stub_request(:put, PUT_URL).to_return(status: 204)

    [ "[]", "null", "\"sgid\"", "3" ].each do |body|
      stub_request(:post, CREATE_URL)
        .to_return(status: 200, body: body, headers: { "Content-Type" => "application/json" })

      error = assert_raises(Basecamp::ApiError, body) do
        @account.attachments.upload("hello upload", filename: "logo.png")
      end
      assert_match(/attachable_sgid|direct upload/, error.message, body)
    end

    assert_not_requested put
  end
end
