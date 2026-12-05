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
  PUT_URL = "https://3.basecampapi.com/12345/attachments/direct_uploads/#{SGID}".freeze

  def setup
    @account = create_account_client(account_id: "12345")
  end

  def created(overrides = {})
    {
      "id" => 1_046_628_513,
      "attachable_sgid" => SGID,
      "filename" => "logo.png",
      "content_type" => "image/png",
      "byte_size" => 12,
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

  def test_a_503_put_is_resent_whole_and_succeeds
    stub_create
    stub_request(:put, PUT_URL).to_return({ status: 503 }, { status: 204 })

    result = fast_retry_account.attachments.upload("hello upload", filename: "logo.png")

    assert_equal SGID, result.attachable_sgid
    assert_requested :post, CREATE_URL, times: 1
    assert_requested :put, PUT_URL, body: "hello upload", times: 2
  end

  def test_a_503_put_from_a_file_reopens_it_for_the_resend
    Tempfile.create([ "report", ".pdf" ]) do |file|
      file.binmode
      file.write("%PDF-1.7 body")
      file.flush
      stub_create
      stub_request(:put, PUT_URL).to_return({ status: 503 }, { status: 204 })

      File.open(file.path, "rb") { |io| fast_retry_account.attachments.upload(io) }

      assert_requested :post, CREATE_URL, times: 1
      assert_requested :put, PUT_URL, body: "%PDF-1.7 body", times: 2
    end
  end

  def test_a_403_put_is_not_resent
    stub_create
    stub_request(:put, PUT_URL).to_return({ status: 403 }, { status: 204 })

    assert_raises(Basecamp::ForbiddenError) { fast_retry_account.attachments.upload("hello upload", filename: "logo.png") }

    assert_requested :put, PUT_URL, times: 1
  end

  # A reader that cannot seek or rewind: a resend would send nothing, so the
  # 503 is raised rather than retried.
  class OneShotReader
    def initialize(data) = @io = StringIO.new(data)
    def read(*args) = @io.read(*args)
  end

  def test_a_503_put_of_a_stream_that_cannot_rewind_is_not_resent
    stub_create
    stub_request(:put, PUT_URL).to_return({ status: 503 }, { status: 204 })

    assert_raises(Basecamp::ApiError) do
      fast_retry_account.attachments.upload(OneShotReader.new("hello upload"), filename: "logo.png", byte_size: 12)
    end

    assert_requested :put, PUT_URL, times: 1
  end

  def test_a_503_put_of_a_pipe_is_surfaced_after_one_put_and_leaves_the_pipe_open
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

  def test_a_503_put_of_a_reader_past_its_start_resends_only_the_remaining_bytes
    stub_create
    stub_request(:put, PUT_URL).to_return({ status: 503 }, { status: 204 })
    io = StringIO.new("XXXhello upload")
    io.read(3)

    fast_retry_account.attachments.upload(io, filename: "logo.png", byte_size: 12)

    assert_requested :put, PUT_URL, body: "hello upload", times: 2
  end

  def refreshing_provider
    Class.new(Basecamp::StaticTokenProvider) do
      def refreshes = @refreshes.to_i
      def refreshable? = true

      def refresh
        @refreshes = refreshes + 1
        true
      end
    end.new(ACCESS_TOKEN)
  end

  def capped_account(provider, max_retries:)
    create_account_client(token_provider: provider, config: Basecamp::Config.new(base_url: BASE_URL, timeout: 5,
      max_retries: max_retries, base_delay: 0.001, max_jitter: 0.0))
  end

  def test_a_401_replay_spends_an_attempt_from_the_put_budget
    provider = refreshing_provider
    stub_create
    stub_request(:put, PUT_URL).to_return({ status: 503 }, { status: 401 }, { status: 204 })

    assert_raises(Basecamp::AuthError) do
      capped_account(provider, max_retries: 2).attachments.upload("hello upload", filename: "logo.png")
    end

    assert_requested :put, PUT_URL, times: 2
    assert_equal 0, provider.refreshes
  end

  def test_a_put_refreshes_at_most_once_across_its_retries
    provider = refreshing_provider
    stub_create
    stub_request(:put, PUT_URL).to_return({ status: 401 }, { status: 503 }, { status: 401 }, { status: 204 })

    error = assert_raises(Basecamp::ApiError) do
      capped_account(provider, max_retries: 2).attachments.upload("hello upload", filename: "logo.png")
    end

    assert_equal 503, error.http_status
    assert_requested :put, PUT_URL, times: 2
    assert_equal 1, provider.refreshes
  end

  def test_a_put_refreshes_once_then_retries_within_its_budget
    provider = refreshing_provider
    stub_create
    stub_request(:put, PUT_URL).to_return({ status: 401 }, { status: 503 }, { status: 204 })

    capped_account(provider, max_retries: 3).attachments.upload("hello upload", filename: "logo.png")

    assert_requested :put, PUT_URL, body: "hello upload", times: 3
    assert_equal 1, provider.refreshes
  end

  def test_a_second_401_on_a_put_is_raised_without_another_refresh
    provider = refreshing_provider
    stub_create
    stub_request(:put, PUT_URL).to_return({ status: 401 }, { status: 401 }, { status: 204 })

    assert_raises(Basecamp::AuthError) do
      capped_account(provider, max_retries: 3).attachments.upload("hello upload", filename: "logo.png")
    end

    assert_requested :put, PUT_URL, times: 2
    assert_equal 1, provider.refreshes
  end

  def test_a_raw_post_keeps_its_single_refresh_and_replay
    provider = refreshing_provider
    post = stub_request(:post, %r{\Ahttps://3\.basecampapi\.com/12345/attachments\.json})
      .to_return({ status: 401 }, { status: 200, body: { attachable_sgid: "x" }.to_json,
        headers: { "Content-Type" => "application/json" } })

    capped_account(provider, max_retries: 1).attachments.create(data: "hello", content_type: "text/plain", name: "a.txt")

    assert_requested post, times: 2
    assert_equal 1, provider.refreshes
  end

  def test_a_raw_post_is_still_sent_once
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
    assert_equal "This direct upload no longer exists: one unused for 30 days is deleted. Start a new upload.",
      error.hint
  end

  def test_forbidden_on_put_gets_its_hint
    stub_create
    stub_request(:put, PUT_URL).to_return(status: 403)

    error = assert_raises(Basecamp::ForbiddenError) do
      @account.attachments.upload("hello upload", filename: "logo.png")
    end

    assert_equal "forbidden", error.code
    assert_equal "This direct upload already holds a different file, or you can't upload to it. Start a new upload.",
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
end
