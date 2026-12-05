# frozen_string_literal: true

require "test_helper"

# Tests for the mention-expanding comment writes (SPEC section 18, Appendix F).
#
# The conformance fixture pins the happy path — people read, then POST, with the
# tag inside the first block. What lives here is the trust boundary the fixture
# cannot reach: that the people read ALWAYS happens, that a failed read posts
# nothing, and that dedupe is on the exact sgid the read returned.
class CommentsMentionsTest < Minitest::Test
  include TestHelper

  RECORDING_ID = 1069479351

  def setup
    @account = create_account_client(account_id: "12345")
  end

  # The older Rails envelope, with a synthetic signature. Nothing verifies it.
  def person_sgid(id, signature: "abc123")
    gid = "gid://bc3/Person/#{id}"
    payload = "\x04\x08{\aI\"\bgid\x06:\x06ET" + marshal_string(gid) +
              "I\"\fpurpose\x06;\x00T" + marshal_string("attachable")
    "#{[ payload.b ].pack("m0").tr("+/", "-_").delete("=")}--#{signature}"
  end

  def marshal_string(value)
    bytes = value.b
    "I\"" + (bytes.bytesize + 5).chr + bytes + "\x06:\x06ET"
  end

  def stub_person(id, sgid: nil, status: 200)
    stub_request(:get, "#{BASE_URL}/12345/people/#{id}.json")
      .to_return(
        status: status,
        body: { "id" => id, "name" => "Person #{id}", "attachable_sgid" => sgid || person_sgid(id) }.to_json,
        headers: { "Content-Type" => "application/json" }
      )
  end

  def stub_comment_create
    stub_post("/12345/recordings/#{RECORDING_ID}/comments.json", response_body: { "id" => 1, "type" => "Comment" })
  end

  def test_expand_mentions_returns_content_unchanged_with_no_ids
    assert_equal "<div>hi</div>", @account.comments.expand_mentions(content: "<div>hi</div>", person_ids: nil)
    assert_equal "<div>hi</div>", @account.comments.expand_mentions(content: "<div>hi</div>", person_ids: [])
    assert_not_requested(:any, %r{\A#{Regexp.escape(BASE_URL)}})
  end

  def test_expand_mentions_reads_each_distinct_id_once
    stub_person(101)

    expanded = @account.comments.expand_mentions(content: "<div>hi</div>", person_ids: [ 101, 101 ])

    assert_requested(:get, "#{BASE_URL}/12345/people/101.json", times: 1)
    assert_equal [ 101 ], Basecamp::Mentions.mentioned_person_ids(expanded)
  end

  def test_expand_mentions_always_reads_even_when_the_content_names_the_person
    # An sgid already in the content is unsigned and cannot prove the person is
    # mentioned, so it never stands in for the authoritative read. A forged or
    # stale tag naming the right id must not suppress the real mention.
    stale = %(<div><bc-attachment sgid="#{person_sgid(102, signature: "forged")}"></bc-attachment> hi</div>)
    stub_person(102)

    expanded = @account.comments.expand_mentions(content: stale, person_ids: [ 102 ])

    assert_requested(:get, "#{BASE_URL}/12345/people/102.json", times: 1)
    assert_equal 2, Basecamp::Mentions.bc_attachment_sgids(expanded).length
  end

  def test_expand_mentions_adds_nothing_for_the_exact_sgid_the_read_returned
    sgid = person_sgid(103)
    already = %(<div><bc-attachment sgid="#{sgid}"></bc-attachment> hi</div>)
    stub_person(103, sgid: sgid)

    assert_equal already, @account.comments.expand_mentions(content: already, person_ids: [ 103 ])
  end

  def test_expand_mentions_refuses_a_malformed_id_rather_than_mentioning_another_person
    # Coercing would read person 7 for "7abc" and post a valid mention for the
    # wrong person — the authoritative read would succeed and hide it.
    [ "7abc", 7.9, nil, "", "7_0", " 7 ", "+7" ].each do |malformed|
      assert_raises(Basecamp::UsageError) do
        @account.comments.expand_mentions(content: "<div>hi</div>", person_ids: [ malformed ])
      end
    end
    assert_not_requested(:any, %r{\A#{Regexp.escape(BASE_URL)}})
  end

  def test_expand_mentions_refuses_a_non_positive_id_before_any_read
    assert_raises(Basecamp::UsageError) do
      @account.comments.expand_mentions(content: "<div>hi</div>", person_ids: [ 0 ])
    end
    assert_raises(Basecamp::UsageError) do
      @account.comments.expand_mentions(content: "<div>hi</div>", person_ids: [ -1 ])
    end
    assert_not_requested(:any, %r{\A#{Regexp.escape(BASE_URL)}})
  end

  def test_a_failed_person_read_posts_nothing
    # Nothing is posted on a partial mention list.
    stub_person(104)
    stub_request(:get, "#{BASE_URL}/12345/people/105.json")
      .to_return(status: 404, body: { "error" => "Not found" }.to_json,
                 headers: { "Content-Type" => "application/json" })
    stub_comment_create

    assert_raises(Basecamp::NotFoundError) do
      @account.comments.create_with_mentions(
        recording_id: RECORDING_ID, content: "<div>hi</div>", person_ids: [ 104, 105 ]
      )
    end

    assert_not_requested(:post, "#{BASE_URL}/12345/recordings/#{RECORDING_ID}/comments.json")
  end

  def test_a_person_the_read_returns_without_an_sgid_fails_the_expansion
    # A projection from somewhere other than a people read carries no
    # attachable_sgid, and a mention cannot be written without one.
    stub_request(:get, "#{BASE_URL}/12345/people/106.json")
      .to_return(status: 200, body: { "id" => 106, "name" => "No sgid" }.to_json,
                 headers: { "Content-Type" => "application/json" })

    assert_raises(Basecamp::UsageError) do
      @account.comments.expand_mentions(content: "<div>hi</div>", person_ids: [ 106 ])
    end
  end

  def test_create_with_mentions_reads_before_it_writes
    stub_person(107)
    stub_comment_create

    @account.comments.create_with_mentions(
      recording_id: RECORDING_ID, content: "<div>On it.</div>", person_ids: [ 107 ]
    )

    assert_requested(:get, "#{BASE_URL}/12345/people/107.json", times: 1)
    assert_requested(:post, "#{BASE_URL}/12345/recordings/#{RECORDING_ID}/comments.json", times: 1) do |request|
      JSON.parse(request.body)["content"] ==
        %(<div><bc-attachment sgid="#{person_sgid(107)}"></bc-attachment> On it.</div>)
    end
  end

  def test_create_with_mentions_posts_plain_content_when_nobody_is_mentioned
    stub_comment_create

    @account.comments.create_with_mentions(recording_id: RECORDING_ID, content: "<div>On it.</div>")

    assert_requested(:post, "#{BASE_URL}/12345/recordings/#{RECORDING_ID}/comments.json", times: 1) do |request|
      JSON.parse(request.body)["content"] == "<div>On it.</div>"
    end
  end

  def test_create_with_mentions_refuses_an_id_that_is_not_one
    # Ruby has no int64 to receive this in, so a value that is not an id at all
    # is refused before any read or write.
    assert_raises(Basecamp::UsageError) do
      @account.comments.create_with_mentions(recording_id: "12oops", content: "<div>hi</div>")
    end
    assert_not_requested(:any, %r{\A#{Regexp.escape(BASE_URL)}})
  end

  def test_create_with_mentions_does_not_invent_a_positivity_rule
    # The reference validates the CONTENT only and sends whatever id it is
    # given, so a zero goes to the wire and comes back a 404, as it does there.
    # Refusing it locally would be this port inventing a rule — which it did,
    # briefly, on a reviewer's suggestion, before the reference was checked.
    stub_request(:post, "#{BASE_URL}/12345/recordings/0/comments.json")
      .to_return(status: 404, body: '{"error":"Not found"}', headers: { "Content-Type" => "application/json" })

    assert_raises(Basecamp::NotFoundError) do
      @account.comments.create_with_mentions(recording_id: 0, content: "<div>hi</div>")
    end
    assert_requested(:post, "#{BASE_URL}/12345/recordings/0/comments.json", times: 1)
  end

  def test_create_with_mentions_requires_content
    assert_raises(Basecamp::UsageError) do
      @account.comments.create_with_mentions(recording_id: RECORDING_ID, content: "", person_ids: [ 108 ])
    end
    assert_not_requested(:any, %r{\A#{Regexp.escape(BASE_URL)}})
  end

  def test_content_that_is_not_a_string_is_refused_before_anything_is_posted
    # `content.to_s.empty?` validated a coerced copy and then handed the
    # ORIGINAL to create, so one argument produced two different wire bodies: a
    # Hash was posted as a JSON object when no mentions were asked for, and was
    # rendered into Ruby text by with_mentions when they were. The reference
    # takes `content string`, so neither can happen there.
    [ { "a" => 1 }, [ "x" ], 5, true, :sym, nil ].each do |content|
      stub_comment_create
      stub_person(108)

      assert_raises(Basecamp::UsageError, "content of #{content.inspect} with no mentions") do
        @account.comments.create_with_mentions(recording_id: RECORDING_ID, content: content)
      end
      assert_raises(Basecamp::UsageError, "content of #{content.inspect} with mentions") do
        @account.comments.create_with_mentions(
          recording_id: RECORDING_ID, content: content, person_ids: [ 108 ]
        )
      end
      # Refused before the wire, both ways round.
      assert_not_requested(:post, "#{BASE_URL}/12345/recordings/#{RECORDING_ID}/comments.json")
      assert_raises(Basecamp::UsageError) do
        @account.comments.expand_mentions(content: content, person_ids: [ 108 ])
      end
      WebMock.reset!
    end
  end

  def test_a_person_read_that_is_not_an_object_fails_the_whole_write
    # The single most dangerous fail-open in either composite, because it is a
    # WRITE and it was silent. The people reads were collected with filter_map,
    # which drops a falsy element as readily as the duplicate it was there to
    # skip — so a 200 carrying `null` removed that mention and POSTED the
    # comment anyway, telling the caller it had succeeded. This method's own
    # doc promised the opposite: "nothing is posted on a partial mention list".
    [ "null", "false", '"scalar"', "[]", "5" ].each do |body|
      stub_request(:get, "#{BASE_URL}/12345/people/108.json")
        .to_return(status: 200, body: body, headers: { "Content-Type" => "application/json" })
      stub_comment_create

      error = assert_raises(Basecamp::ApiError, "a person body of #{body}") do
        @account.comments.create_with_mentions(
          recording_id: RECORDING_ID, content: "<div>ship it</div>", person_ids: [ 108 ]
        )
      end

      assert_not error.retryable?
      assert_not_requested(:post, "#{BASE_URL}/12345/recordings/#{RECORDING_ID}/comments.json")
      WebMock.reset!
    end
  end

  def test_the_generated_create_is_still_reachable_unchanged
    # The composite is prepended, not substituted: `create` is still the plain
    # single POST that writes exactly what it is given.
    stub_comment_create

    @account.comments.create(recording_id: RECORDING_ID, content: %(<div>@nobody</div>))

    assert_requested(:post, "#{BASE_URL}/12345/recordings/#{RECORDING_ID}/comments.json", times: 1)
  end
end
