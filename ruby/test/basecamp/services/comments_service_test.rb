# frozen_string_literal: true

# Tests for the CommentsService (generated from OpenAPI spec)
#
# Note: Generated services are spec-conformant:
# - Single-resource paths carry .json (get, update)
# - No client-side validation (API validates)

require "test_helper"

class CommentsServiceTest < Minitest::Test
  include TestHelper

  def setup
    @account = create_account_client(account_id: "12345")
  end

  def sample_comment(id: nil, content: nil)
    fixture = load_fixture("comments/get.json")
    fixture.merge "id" => id || fixture["id"], "content" => content || fixture["content"]
  end

  def test_list_comments
    stub_get("/12345/recordings/200/comments.json",
             response_body: [ sample_comment, sample_comment(id: 2, content: "<p>I agree!</p>") ])

    comments = @account.comments.list(recording_id: 200).to_a

    assert_equal 2, comments.length
    assert_equal load_fixture("comments/get.json")["content"], comments[0]["content"]
    assert_equal "<p>I agree!</p>", comments[1]["content"]
  end

  def test_get_comment
    # Generated service: /comments/{id}.json
    stub_get("/12345/comments/200.json", response_body: sample_comment(id: 200))

    comment = @account.comments.get(comment_id: 200)

    assert_equal 200, comment["id"]
    assert_equal load_fixture("comments/get.json")["content"], comment["content"]
  end

  def test_create_comment
    new_comment = sample_comment(id: 999, content: "<p>New comment</p>")
    stub_post("/12345/recordings/200/comments.json", response_body: new_comment)

    comment = @account.comments.create(
      recording_id: 200,
      content: "<p>New comment</p>"
    )

    assert_equal 999, comment["id"]
    assert_equal "<p>New comment</p>", comment["content"]
  end

  def test_create_a_reply_sends_the_original_and_the_excerpt
    post = stub_request(:post, "https://3.basecampapi.com/12345/recordings/200/comments.json")
      .with(body: { content: "Agreed", original_id: 199, excerpt: "ship it" }.to_json)
      .to_return(status: 201, body: sample_comment(id: 999).merge("original_id" => 199, "excerpt" => "ship it").to_json,
                 headers: { "Content-Type" => "application/json" })

    comment = @account.comments.create(recording_id: 200, content: "Agreed", original_id: 199, excerpt: "ship it")

    assert_equal [ 199, "ship it" ], comment.values_at("original_id", "excerpt")
    assert_requested post, times: 1
  end

  def test_create_a_reply_to_a_missing_comment_raises_not_found
    stub_request(:post, "https://3.basecampapi.com/12345/recordings/200/comments.json").to_return(status: 404)

    assert_raises(Basecamp::NotFoundError) do
      @account.comments.create(recording_id: 200, content: "Agreed", original_id: 199)
    end
  end

  def test_update_comment
    # Generated service: /comments/{id}.json
    updated_comment = sample_comment(id: 200, content: "<p>Updated comment</p>")
    stub_put("/12345/comments/200.json", response_body: updated_comment)

    comment = @account.comments.update(
      comment_id: 200,
      content: "<p>Updated comment</p>"
    )

    assert_equal "<p>Updated comment</p>", comment["content"]
  end

  def test_update_sends_the_content_version_and_raises_the_conflict_once
    put = stub_request(:put, "https://3.basecampapi.com/12345/comments/200.json")
      .with(body: { content: "new", content_version: "1" }.to_json)
      .to_return(status: 409, body: { error: "Changed after you read it", content_version: "1069479412" }.to_json,
                 headers: { "Content-Type" => "application/json" })

    error = assert_raises(Basecamp::ContentVersionConflictError) do
      @account.comments.update(comment_id: 200, content: "new", content_version: "1")
    end

    assert_equal "1069479412", error.content_version
    assert_requested put, times: 1
  end

  # The typed decode (Basecamp::Types::Comment → RichTextAttachment) carries the
  # rich-text content's inline files. Pixel dimensions arrive float-spelled
  # (1024.0) for images and null for non-image blobs; parse_integer decodes
  # both faithfully — 1024.0 → 1024 (a Float rounds) and null → nil. This is a
  # decode-only assertion: re-encoding a nil dimension is out of scope here,
  # since to_h calls .compact and drops the nil key (an SDK-wide encoder
  # behavior documented in SPEC.md §10 Type Fidelity).
  def test_content_attachment_dimensions_decode
    comment = Basecamp::Types::Comment.new(
      "id" => 456,
      "content" => "<p>Great work!</p>",
      "content_attachments" => [
        {
          "id" => 1_069_480_010, "sgid" => "BAh-img", "filename" => "celebration.png",
          "content_type" => "image/png", "byte_size" => 284_111,
          "download_url" => "https://3.basecampapi.com/12345/buckets/1/blobs/img/download/celebration.png",
          "width" => 1024.0, "height" => 768, "previewable" => true,
          "preview_url" => "https://3.basecampapi.com/12345/buckets/1/blobs/img/previews/celebration.png",
          "thumbnail_url" => "https://3.basecampapi.com/12345/buckets/1/blobs/img/thumbnails/celebration.png"
        },
        {
          "id" => 1_069_480_011, "sgid" => "BAh-pdf", "filename" => "notes.pdf",
          "content_type" => "application/pdf", "byte_size" => 1_048_576,
          "download_url" => "https://3.basecampapi.com/12345/buckets/1/blobs/pdf/download/notes.pdf",
          "width" => nil, "height" => nil, "previewable" => false,
          "preview_url" => "https://3.basecampapi.com/12345/buckets/1/blobs/pdf/previews/notes.pdf",
          "thumbnail_url" => "https://3.basecampapi.com/12345/buckets/1/blobs/pdf/thumbnails/notes.pdf"
        }
      ]
    )

    image, pdf = comment.content_attachments

    # Float-spelled 1024.0 decodes to the integer 1024.
    assert_equal 1024, image.width
    assert_equal 768, image.height
    assert_equal "image/png", image.content_type

    # null dimensions decode to nil (not a sentinel 0).
    assert_nil pdf.width
    assert_nil pdf.height
  end

  # BC3 serves real fractions for pixel dimensions: an upload's width/height
  # straight from the file analyzer (a PDF page in points, a scaled image), and
  # computed rich-text and search attachment sizes. Each reads as the nearest
  # integer, half away from zero, as the other SDKs read it.
  def test_fractional_dimensions_round_half_away_from_zero
    upload = Basecamp::Types::Upload.new(
      "id" => 101, "filename" => "deck.pdf", "width" => 538.125, "height" => 1012.5,
      "description_attachments" => [
        { "id" => 201, "filename" => "chart.png", "width" => 628.0261175288799, "height" => 3413.333333333333 }
      ]
    )
    assert_equal [ 538, 1013 ], [ upload.width, upload.height ]
    chart = upload.description_attachments.first
    assert_equal [ 628, 3413 ], [ chart.width, chart.height ]

    hit = Basecamp::Types::SearchResult.new("width" => 1188.99, "height" => 751.9999999999999)
    assert_equal [ 1189, 752 ], [ hit.width, hit.height ]

    {
      -752.5 => -753, 752.5 => 753, 0.5 => 1, -0.5 => -1, 0.49999999999999994 => 0,
      1024 => 1024, "752" => 752
    }.each do |wire, expected|
      assert_equal expected, Basecamp::Types::Upload.new("width" => wire).width, wire.inspect
    end
  end
end
