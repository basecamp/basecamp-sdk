# frozen_string_literal: true

require "test_helper"

class SearchServiceTest < Minitest::Test
  include TestHelper

  def setup
    @account = create_account_client(account_id: "12345")
  end

  def test_search
    results = [
      # The search projection carries the matching type's rich-text companion
      # array; a Message result surfaces content_attachments.
      # BC3 emits `json.content nil` / `json.description nil` unconditionally on
      # every search result, so both keys are always present and always null. A
      # stub that omits them is a payload the API cannot produce.
      { "id" => 1, "title" => "Quarterly Report", "type" => "Message", "content_attachments" => [],
        "url" => "https://3.basecampapi.com/12345/buckets/1/messages/1.json",
        "app_url" => "https://3.basecamp.com/12345/buckets/1/messages/1",
        "content" => nil, "description" => nil,
        "plain_text_content" => "Q1 <mark class=\"circled-text\"><span></span>Report</mark> summary." },
      { "id" => 2, "title" => "Q1 Report Draft", "type" => "Document", "content_attachments" => [],
        "url" => "https://3.basecampapi.com/12345/buckets/1/documents/2.json",
        "app_url" => "https://3.basecamp.com/12345/buckets/1/documents/2",
        "content" => nil, "description" => nil },
      # A file-attachment hit (searches/_attachment.json.jbuilder): the one
      # branch that omits the id/title/type/url/app_url envelope keys and
      # carries the ten file keys instead. width/height ride only on
      # previewable files and may arrive float-spelled (1920.0).
      { "parent" => { "id" => 10, "title" => "Message Board", "type" => "Message",
                      "url" => "https://3.basecampapi.com/12345/buckets/1/messages/11.json",
                      "app_url" => "https://3.basecamp.com/12345/buckets/1/messages/11" },
        "bucket" => { "id" => 1, "name" => "Leto", "type" => "Project" },
        "created_at" => "2022-10-28T15:25:00.000Z",
        "filename" => "leto-hero.jpg", "content_type" => "image/jpeg",
        "byte_size" => 512000, "previewable" => true,
        "width" => 1920.0, "height" => 1080,
        "preview_url" => "https://3.basecampapi.com/12345/blobs/hero/previews/leto-hero.jpg",
        "thumbnail_url" => "https://3.basecampapi.com/12345/blobs/hero/thumbnails/leto-hero.jpg",
        "download_url" => "https://3.basecampapi.com/12345/blobs/hero/download/leto-hero.jpg",
        "app_download_url" => "https://3.basecamp.com/12345/blobs/hero/download/leto-hero.jpg",
        "content" => nil, "description" => nil }
    ]
    stub_request(:get, "https://3.basecampapi.com/12345/search.json")
      .with(query: { q: "quarterly report" })
      .to_return(status: 200, body: results.to_json)

    result = @account.search.search(q: "quarterly report").to_a

    assert_equal 3, result.length
    assert_equal "Quarterly Report", result[0]["title"]
    # The optional projection array surfaces on each matching-type result.
    assert_equal [], result[0]["content_attachments"]
    assert_equal [], result[1]["content_attachments"]

    # Present and null, never absent.
    result.each do |r|
      assert r.key?("content"), "content must be present on every search result"
      assert_nil r["content"]
      assert r.key?("description"), "description must be present on every search result"
      assert_nil r["description"]
    end
    assert_includes result[0]["plain_text_content"], "circled-text"
    assert_nil result[1]["plain_text_content"]

    # The file-attachment hit: no envelope keys, file keys instead.
    hit = result[2]
    %w[id title type url app_url].each do |key|
      assert_not hit.key?(key), "attachment hit must omit #{key}"
    end
    assert_equal "leto-hero.jpg", hit["filename"]
    assert_equal "image/jpeg", hit["content_type"]
    assert_equal 512000, hit["byte_size"]
    assert hit["previewable"]
    assert_equal 1920, hit["width"]
    assert_equal 1080, hit["height"]
    assert_includes hit["preview_url"], "/previews/"
    assert_includes hit["thumbnail_url"], "/thumbnails/"
    assert_includes hit["download_url"], "/download/"
    assert_includes hit["app_download_url"], "/download/"
    assert_equal "Message", hit.dig("parent", "type")
  end

  def test_search_with_sort
    results = [ { "id" => 3, "title" => "Recent Doc", "type" => "Document" } ]
    stub_request(:get, "https://3.basecampapi.com/12345/search.json")
      .with(query: { q: "doc", sort: "best_match" })
      .to_return(status: 200, body: results.to_json)

    result = @account.search.search(q: "doc", sort: "best_match").to_a

    assert_equal 1, result.length
  end

  # Faraday's NestedParamsEncoder serializes an array kwarg keyed by the clean
  # name (bucket_ids) into the bracketed repeated form (bucket_ids[]=1&...),
  # which is the only form Rails' permit(bucket_ids: []) accepts. The exact
  # query match also proves no bare `bucket_ids` key leaks through.
  def test_search_encodes_array_filters_as_bracketed_keys
    # WebMock encodes an array-valued hash key into the bracketed repeated form
    # (bucket_ids => [1,2] ⇒ bucket_ids[]=1&bucket_ids[]=2), matching the wire.
    # The exact (non-hash_including) match proves no bare key leaks through.
    stub_request(:get, "https://3.basecampapi.com/12345/search.json")
      .with(query: {
        "q" => "hello",
        "bucket_ids" => %w[1 2],
        "type_names" => %w[Message Todo],
        "creator_ids" => %w[7]
      })
      .to_return(status: 200, body: [].to_json)

    result = @account.search.search(
      q: "hello",
      bucket_ids: [ 1, 2 ],
      type_names: %w[Message Todo],
      creator_ids: [ 7 ]
    ).to_a

    assert_equal 0, result.length
  end

  # An empty array filter means "no filter" and must be omitted entirely — a
  # bare `bucket_ids[]` would be normalized to a bogus [0] project filter by
  # Rails. compact_query_params drops empty arrays (unlike compact_params).
  def test_search_omits_empty_array_filters
    stub_request(:get, "https://3.basecampapi.com/12345/search.json")
      .with(query: { "q" => "hello", "type_names" => %w[Message] })
      .to_return(status: 200, body: [].to_json)

    result = @account.search.search(
      q: "hello",
      type_names: %w[Message],
      bucket_ids: [],
      creator_ids: []
    ).to_a

    assert_equal 0, result.length
  end

  # Exercises the full filter surface: arrays, scalars, and deprecated singulars.
  def test_search_encodes_full_filter_surface
    stub_request(:get, "https://3.basecampapi.com/12345/search.json")
      .with(query: {
        "q" => "hello",
        "bucket_ids" => %w[1 2],
        "type_names" => %w[Message],
        "creator_ids" => %w[7],
        "file_type" => "Image",
        "exclude_chat" => "true",
        "since" => "last_30_days",
        "sort" => "recency",
        "type" => "Message",
        "bucket_id" => "9",
        "creator_id" => "3"
      })
      .to_return(status: 200, body: [].to_json)

    result = @account.search.search(
      q: "hello",
      bucket_ids: [ 1, 2 ],
      type_names: %w[Message],
      creator_ids: [ 7 ],
      file_type: "Image",
      exclude_chat: true,
      since: "last_30_days",
      sort: "recency",
      type: "Message",
      bucket_id: 9,
      creator_id: 3
    ).to_a

    assert_equal 0, result.length
  end

  # BC3 #14236: since=custom with from and to.
  def test_search_encodes_custom_date_range
    stub_request(:get, "https://3.basecampapi.com/12345/search.json")
      .with(query: { "q" => "hello", "since" => "custom", "from" => "2026-11-01", "to" => "2026-11-15" })
      .to_return(status: 200, body: [].to_json)

    result = @account.search.search(q: "hello", since: "custom", from: "2026-11-01", to: "2026-11-15").to_a

    assert_equal 0, result.length
  end

  # The four branches api_search_result_template_path special-cases, against the
  # shared, coverage-guarded body rather than an invented one. Reading
  # spec/fixtures/search/results.json from disk is deliberate: it is the copy
  # `make check-fixture-coverage` validates against the generated SearchResult
  # schema and the copy the conformance runners assert against, so a branch that
  # changes shape upstream cannot pass here while failing there.
  def test_search_special_branches_from_shared_fixture
    results = load_fixture("search/results.json")
    stub_request(:get, "https://3.basecampapi.com/12345/search.json")
      .with(query: { q: "Leto" })
      .to_return(status: 200, body: results.to_json)

    hits = @account.search.search(q: "Leto").to_a

    assert_equal 8, hits.length

    # bubble_up_url rides the polymorphic projection: todolists/_todolist is the
    # only partial that passes bubbleupable: true.
    assert_equal [ "Todolist" ], hits.select { |h| h.key?("bubble_up_url") }.map { |h| h["type"] }

    # The file-attachment branch writes its own projection instead of decorating
    # the recording envelope, so the ABSENCE of these five is the discriminator.
    attachment = hits.find { |h| !h.key?("type") }
    assert_not_nil attachment, "expected a file-attachment hit"
    %w[id title type url app_url].each do |key|
      assert_not attachment.key?(key), "attachment hit must omit #{key}"
    end
    assert_equal "leto-hero.jpg", attachment["filename"]
    assert_equal 512000, attachment["byte_size"]
    # Float-spelled on the wire (1920.0); Ruby has no typed model, so the caller
    # receives the Float. The narrowing is enforced in the statically-typed
    # tiers and by the conformance fixture.
    assert_equal 1920, attachment["width"]
    assert_equal 1080, attachment["height"]
    # Present-and-null on every branch, this one included.
    assert attachment.key?("content")
    assert_nil attachment["content"]
    assert attachment.key?("description")
    assert_nil attachment["description"]

    # A chat upload line's attachments is a BESPOKE six-key aggregate the line
    # builds inline — not a RichTextAttachment: no id, no sgid, no preview keys.
    upload_line = hits.find { |h| h["type"] == "Chat::Lines::Upload" }
    assert_not_nil upload_line, "expected a chat upload-line hit"
    assert_equal 1, upload_line["boosts_count"]
    assert_includes upload_line["boosts_url"], "/boosts.json"
    bespoke = upload_line["attachments"].first
    assert_equal %w[byte_size content_type download_url filename title url], bespoke.keys.sort
    assert_equal "leto-benchmarks.pdf", bespoke["title"]
    assert_equal "application/pdf", bespoke["content_type"]

    # A kanban list layers the list partial over the envelope. color is emitted
    # unconditionally with a null value when unset, and on_hold is a whole
    # nested list rather than a flag.
    kanban = hits.find { |h| h["type"] == "Kanban::Column" }
    assert_not_nil kanban, "expected a kanban-list hit"
    assert_equal 4, kanban["cards_count"]
    assert_equal 1, kanban["comment_count"]
    assert_includes kanban["cards_url"], "/cards.json"
    assert kanban.key?("color")
    assert_nil kanban["color"]
    assert_includes kanban["subscription_url"], "/subscription.json"
    assert_equal 2, kanban["position"]
    assert_equal [ "Victor Cooper" ], kanban["subscribers"].map { |p| p["name"] }
    assert_equal 0, kanban.dig("on_hold", "cards_count")

    # A gauge needle is both commentable and boostable, so it carries BOTH count
    # pairs, plus the branch partial's singular comment_count. Its attachments
    # is the OTHER variant — the rich-text one, with id and sgid populated.
    needle = hits.find { |h| h["type"] == "Gauge::Needle" }
    assert_not_nil needle, "expected a gauge-needle hit"
    assert_equal 2, needle["comments_count"]
    assert_equal 2, needle["comment_count"]
    assert_equal 3, needle["boosts_count"]
    assert_equal "green", needle["color"]
    assert_equal 72, needle["position"]
    assert_nil needle["description"]
    assert_equal 1, needle["description_attachments"].length
    rich_text = needle["attachments"].first
    assert_equal 1069479631, rich_text["id"]
    assert rich_text["sgid"].end_with?("--srchndl1")
    assert_equal 1024, rich_text["width"]
  end

  def test_metadata
    metadata = {
      "recording_search_types" => [
        { "key" => nil, "value" => "Everything" },
        { "key" => "Message", "value" => "Messages" }
      ],
      "file_search_types" => [
        { "key" => nil, "value" => "All files" },
        { "key" => "Image", "value" => "Images" }
      ],
      "default_creator_label" => "Anyone",
      "default_bucket_label" => "All projects",
      "default_circle_label" => "All pings",
      "default_file_type_label" => "All files",
      "default_type_label" => "Everything"
    }
    stub_get("/12345/searches/metadata.json", response_body: metadata)

    result = @account.search.metadata

    assert_equal 2, result["recording_search_types"].length
    assert_nil result["recording_search_types"][0]["key"]
    assert_equal "Messages", result["recording_search_types"][1]["value"]
    assert_equal "Image", result["file_search_types"][1]["key"]
    assert_equal "Anyone", result["default_creator_label"]
    assert_equal "Everything", result["default_type_label"]
  end

  def test_search_carries_each_recordables_own_fields
    stub_request(:get, "https://3.basecampapi.com/12345/search.json")
      .with(query: { q: "Leto" })
      .to_return(status: 200, body: load_fixture("search/recordable_results.json").to_json)

    hits = @account.search.search(q: "Leto").to_a
    all_day, timed, todo, todolist, folder, message = hits

    assert_equal [ true, "2026-12-08", "2026-12-10" ], all_day.values_at("all_day", "starts_at", "ends_at")
    assert_equal [ false, "2026-12-09T15:00:00.000Z" ], timed.values_at("all_day", "starts_at")
    assert_equal [ true, false ], [ todo["completed"], todolist["completed"] ]
    assert_equal [ 3, 12, 0 ], folder.values_at("documents_count", "uploads_count", "vaults_count")
    assert_equal [ "Leto offsite", "Leto review", nil ], [ all_day, timed, todolist ].map { |hit| hit["summary"] }
    assert_equal "Leto launch list", todolist["name"]
    assert_equal [ "The hinge, exploded", nil ], message["attachments"].map { |a| a["caption"] }

    typed = Basecamp::Types::SearchResult.new(folder)
    assert_equal [ 3, 12, 0 ], [ typed.documents_count, typed.uploads_count, typed.vaults_count ]
    assert_equal "2026-12-08", Basecamp::Types::SearchResult.new(all_day).starts_at
    assert_equal true, Basecamp::Types::SearchResult.new(todo).completed
    assert_equal "Leto offsite", Basecamp::Types::SearchResult.new(all_day).summary
    assert_equal "Leto launch list", Basecamp::Types::SearchResult.new(todolist).name
    assert_equal "The hinge, exploded", Basecamp::Types::SearchResultAttachment.new(message["attachments"].first).caption
  end
end
