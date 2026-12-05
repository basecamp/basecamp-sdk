# frozen_string_literal: true

# SPEC.md section 24 "Link Validation", asserted on the validator directly:
# every generated link sibling sends only what this lets through.

require "test_helper"

class LinkValidationTest < Minitest::Test
  API = "https://3.basecampapi.com"
  BOOKMARK = "#{API}/999/my/bookmarks/BAh7BkkiCGdpZAY6BkVU--0a1b2c.json".freeze

  def validate(link, link_class = Basecamp::Links::BookmarkLink, base_url: API, account_id: "999")
    Basecamp::LinkValidation.validate!(link, link_class: link_class, base_url: base_url, account_id: account_id)
  end

  def assert_refused(link, link_class = Basecamp::Links::BookmarkLink, pattern = nil, **kwargs)
    error = assert_raises(Basecamp::UsageError) { validate(link, link_class, **kwargs) }
    assert_equal "usage", error.code
    assert_match(pattern, error.message) if pattern
    error
  end

  def test_a_link_on_the_api_origin_is_returned_unchanged
    assert_equal BOOKMARK, validate(BOOKMARK)
    assert_equal BOOKMARK, validate(Basecamp::Links::BookmarkLink.new(BOOKMARK))
  end

  def test_a_query_is_refused
    assert_refused("#{API}/999/my/bookmarks/abc?b=2&a=1", Basecamp::Links::BookmarkLink, /query/)
    assert_refused("#{API}/999/my/bookmarks/abc?")
  end

  def test_a_fragment_is_refused
    assert_refused("#{API}/999/my/bookmarks/abc#top", Basecamp::Links::BookmarkLink, /fragment/)
    assert_refused("#{API}/999/my/bookmarks/abc#")
  end

  def test_userinfo_is_refused
    assert_refused("https://u:p@3.basecampapi.com/999/my/bookmarks/abc", Basecamp::Links::BookmarkLink, /userinfo/)
    assert_refused("https://u@3.basecampapi.com/999/my/bookmarks/abc")
    # An empty "@", which URI.parse drops, is judged on the string as written.
    assert_refused("https://@3.basecampapi.com/999/my/bookmarks/abc", Basecamp::Links::BookmarkLink, /userinfo/)
    # An "@" in the path is not userinfo.
    assert_equal "#{API}/999/my/bookmarks/a@b", validate("#{API}/999/my/bookmarks/a@b")
  end

  def test_empty_segments_are_refused
    assert_refused("#{API}/999//my/bookmarks/abc", Basecamp::Links::BookmarkLink, /empty, dot or encoded-backslash path segment/)
    assert_refused("#{API}//999/my/bookmarks/abc")
    assert_refused("#{API}/999/buckets/5/recordings/42/subscription/", Basecamp::Links::SubscriptionLink)
  end

  def test_dot_segments_in_any_case_or_encoding_are_refused
    [ ".", "..", "%2e", "%2E", "%2e%2e", ".%2E", "%2E." ].each do |dots|
      assert_refused("#{API}/999/#{dots}/my/bookmarks/abc")
    end
    assert_refused("#{API}/999/../1234/my/bookmarks/abc")
    assert_refused("#{API}/999/my/bookmarks/..")
    # A dot inside a segment is just a character.
    assert_equal "#{API}/999/my/bookmarks/a..b", validate("#{API}/999/my/bookmarks/a..b")
  end

  def test_a_literal_backslash_is_refused
    assert_refused("#{API}/999/my/bookmarks/a\\b", Basecamp::Links::BookmarkLink, /backslash/)
    assert_refused("#{API}/999\\..\\1234/my/bookmarks/abc")
  end

  def test_an_encoded_backslash_in_either_case_is_refused
    assert_refused("#{API}/999/my/bookmarks/AB%5Ccd", Basecamp::Links::BookmarkLink, /encoded-backslash/)
    assert_refused("#{API}/999/my/bookmarks/a%5cb")
    assert_refused("#{API}/999/my/bookmarks/BAh7BkkiCGdpZAY6BkVU%5C..%5C--0a1b2c.json")
    assert_refused("#{API}/999%5C..%5C1234/my/bookmarks/abc")
  end

  # bc3's readable_sgid is standard Base64, and Rails writes its "/" as %2F
  # inside the one segment: an encoded separator is accepted, unchanged.
  def test_an_encoded_slash_in_a_wildcard_segment_stays_in_it_and_is_accepted
    [
      [ "#{API}/999/my/unreads/AB%2Fcd%2Bef--12.json", Basecamp::Links::UnreadLink ],
      [ "#{API}/999/my/bookmarks/AB%2fcd--12", Basecamp::Links::BookmarkLink ],
      [ "#{API}/999/my/bookmarks/AB%2Fcd--1.json", Basecamp::Links::BookmarkLink ]
    ].each do |link, link_class|
      url = validate(link, link_class)
      assert_equal link.b, url.b, "returned byte for byte"
    end
    # Still one segment: an encoded slash does not make room for the suffix.
    assert_refused("#{API}/999/my%2Fbookmarks/abc")
    # Outside a segment a * matches, an encoded slash is refused: in the
    # account segment, before the suffix, or in a literal suffix segment.
    assert_refused("#{API}/999%2F1/my/bookmarks/x")
    assert_refused("#{API}/999/buckets/5%2F6/recordings/42/subscription", Basecamp::Links::SubscriptionLink,
      /encoded slash outside/)
    assert_refused("#{API}/999/buckets/5%2f..%2f6/recordings/42/subscription", Basecamp::Links::SubscriptionLink)
    assert_refused("#{API}/999/buckets/5/recordings/42/subscription%2F", Basecamp::Links::SubscriptionLink,
      /encoded slash outside/)
    assert_refused("#{API}/999/todos/1/completion%2Fx.json", Basecamp::Links::TodoCompletionLink)
    # A * in the middle of the suffix (a to-do or step id) takes no %2F:
    # only the sgid that ends my/bookmarks/* and my/unreads/* is Base64.
    assert_refused("#{API}/999/todos/1%2F2/completion.json", Basecamp::Links::TodoCompletionLink, /encoded slash/)
    assert_refused("#{API}/999/subtasks/1%2f2/completion", Basecamp::Links::SubtaskCompletionLink, /encoded slash/)
    # Other escapes in an opaque segment are sent as written.
    assert_equal "#{API}/999/my/bookmarks/BAh7%3D%3D--x", validate("#{API}/999/my/bookmarks/BAh7%3D%3D--x")
  end

  def test_no_part_between_encoded_slashes_in_an_sgid_is_empty_or_a_dot
    [
      "..%2F..%2F1234%2Fx.json", "a%2F..%2Fb", "a%2F%2e%2E%2Fb", "a%2F.%2Fb", "a%2F%2Fb", "%2Fab", "ab%2F", "ab%2F.json"
    ].each do |sgid|
      assert_refused("#{API}/999/my/bookmarks/#{sgid}", Basecamp::Links::BookmarkLink, /encoded slash/)
    end
    assert_refused("#{API}/999/my/unreads/a%2F..", Basecamp::Links::UnreadLink)
  end

  def test_a_doubled_extension_as_the_whole_sgid_matches_nothing
    assert_refused("#{API}/999/my/bookmarks/.json.json", Basecamp::Links::BookmarkLink, /not a Bookmark link/)
    assert_refused("#{API}/999/my/unreads/.json.json", Basecamp::Links::UnreadLink)
    # One .json comes off, and only one.
    assert_equal "#{API}/999/my/bookmarks/x.json.json", validate("#{API}/999/my/bookmarks/x.json.json")
  end

  def test_a_control_space_or_non_ascii_character_is_refused_never_trimmed
    [
      " #{BOOKMARK}", "#{BOOKMARK} ", "\t#{BOOKMARK}", "#{BOOKMARK}\n", "#{BOOKMARK}\r\n",
      "#{API}/999/my/bookmarks/a b.json", "#{API}/999/my/book\tmarks/x.json", "#{API}/999/my/bookmarks/a\0b",
      "#{API}/999/my/bookmarks/a\x7Fb", "#{API}/999/my/bookmarks/caf\u00e9.json", "https://3.basecampapi\u3002com/999/my/bookmarks/x"
    ].each do |link|
      assert_refused(link, Basecamp::Links::BookmarkLink, /space, control or non-ASCII/)
    end
  end

  def test_invalid_utf8_is_a_usage_error
    link = "#{API}/999/my/bookmarks/a\xffb".dup.force_encoding("UTF-8")
    assert_not link.valid_encoding?
    assert_refused(link, Basecamp::Links::BookmarkLink, /non-ASCII/)
    assert_refused("#{API}/999/my/bookmarks/a\xffb".b)
  end

  def test_a_backslash_before_the_path_is_refused
    assert_refused("#{API}\\1234/999/my/bookmarks/x.json", Basecamp::Links::BookmarkLink, /backslash/)
    assert_refused("https:\\\\3.basecampapi.com/999/my/bookmarks/x.json")
    assert_refused("https://3.basecampapi.com\\@evil.example.com/999/my/bookmarks/x.json")
  end

  def test_a_malformed_percent_escape_is_refused
    [ "a%zzb.json", "a%2", "a%", "a%%41", "a%4g" ].each do |sgid|
      assert_refused("#{API}/999/my/bookmarks/#{sgid}", Basecamp::Links::BookmarkLink, /percent escape/)
    end
    assert_refused("https://3.basecampapi%2ecom/999/my/bookmarks/x")
  end

  def test_a_port_must_be_plain_decimal_digits_naming_the_base_origin
    assert_refused("https://3.basecampapi.com:+443/999/my/bookmarks/x", Basecamp::Links::BookmarkLink, /port/)
    assert_refused("https://3.basecampapi.com:/999/my/bookmarks/x", Basecamp::Links::BookmarkLink, /port/)
    assert_refused("https://3.basecampapi.com:0x1bb/999/my/bookmarks/x")
    assert_refused("https://3.basecampapi.com:0/999/my/bookmarks/x", Basecamp::Links::BookmarkLink, /origin/)
    assert_refused("https://3.basecampapi.com:8443/999/my/bookmarks/x", Basecamp::Links::BookmarkLink, /origin/)
    assert_equal "#{API}/999/my/bookmarks/x", validate("https://3.basecampapi.com:443/999/my/bookmarks/x")
    assert_equal "#{API}/999/my/bookmarks/x", validate("https://3.basecampapi.com:0443/999/my/bookmarks/x")
  end

  def test_the_url_sent_is_the_configured_origin_with_the_path_as_written
    assert_equal "#{API}/999/my/bookmarks/AB%2fcd", validate("HTTPS://3.BasecampAPI.com:443/999/my/bookmarks/AB%2fcd")
    assert_equal "http://localhost:3000/999/my/bookmarks/x",
      validate("HTTP://LOCALHOST:3000/999/my/bookmarks/x", base_url: "http://localhost:3000")
  end

  def test_a_refusal_never_names_userinfo_a_query_or_a_fragment
    [
      "https://user:s3cr3t@3.basecampapi.com/999/my/bookmarks/x.json",
      "https://s3cr3t@3.basecampapi.com/999/my/bookmarks/x.json",
      "#{API}/999/my/bookmarks/x.json?token=s3cr3t",
      "#{API}/999/my/bookmarks/x.json#s3cr3t",
      "#{API}/999/my/unreads/x.json?token=s3cr3t",
      " https://user:s3cr3t@evil.example.com/1/x?token=s3cr3t#s3cr3t",
      "https:user:s3cr3t@3.basecampapi.com/999/my/bookmarks/x.json",
      "https://us\ter:s3cr3t@3.basecampapi.com/999/my/bookmarks/x.json"
    ].each do |link|
      error = assert_refused(link)
      assert_no_match(/s3cr3t/, error.message)
      assert_nil error.cause
    end
    assert_match(%r{Link https://3\.basecampapi\.com/999/my/bookmarks/x\.json }, assert_refused("#{API}/999/my/bookmarks/x.json?token=s3cr3t").message)
  end

  def test_an_integer_account_id_compares_as_its_string
    assert_equal BOOKMARK, validate(BOOKMARK, account_id: 999)
  end

  def test_a_relative_link_is_refused
    assert_refused("/999/my/bookmarks/abc.json", Basecamp::Links::BookmarkLink, /not an absolute URL/)
  end

  def test_a_scheme_relative_or_unparsable_link_is_refused
    assert_refused("//3.basecampapi.com/999/my/bookmarks/abc")
    assert_refused("https://3.basecampapi.com/999/my bookmarks/abc")
    assert_refused("https://3.basecampapi.com")
    assert_refused("not a url")
    assert_refused("")
    assert_refused("mailto:")
  end

  def test_something_that_is_not_a_link_is_refused_as_usage
    assert_refused(nil, Basecamp::Links::BookmarkLink, /must be a Basecamp::Links::BookmarkLink or a String/)
    assert_refused(42)
    assert_refused(URI.parse(BOOKMARK))
  end

  def test_a_link_on_another_origin_is_refused
    assert_refused("https://evil.example.com/999/my/bookmarks/abc.json", Basecamp::Links::BookmarkLink, /origin/)
    assert_refused("https://3.basecampapi.com.evil.example/999/my/bookmarks/abc.json")
    assert_refused("https://3.basecampapi.com:8443/999/my/bookmarks/abc.json")
  end

  def test_an_http_downgrade_is_refused
    assert_refused("http://3.basecampapi.com/999/my/bookmarks/abc.json", Basecamp::Links::BookmarkLink, /origin/)
  end

  def test_localhost_gets_no_carve_out
    # Http lets localhost through its own origin guards for development; a link
    # does not get that pass unless localhost IS the configured base URL.
    assert_refused("http://localhost:3000/999/my/bookmarks/abc.json")
    assert_refused("https://localhost/999/my/bookmarks/abc.json")
    assert_equal "http://localhost:3000/999/my/bookmarks/abc.json",
      validate("http://localhost:3000/999/my/bookmarks/abc.json", base_url: "http://localhost:3000")
  end

  def test_scheme_and_host_compare_case_insensitively_and_the_default_port_is_the_origin
    # Sent to the configured origin, not as written (see the next test too).
    assert_equal "#{API}/999/my/bookmarks/abc", validate("HTTPS://3.BasecampAPI.com:443/999/my/bookmarks/abc")
  end

  def test_a_link_for_another_account_is_refused
    assert_refused("#{API}/1234/my/bookmarks/abc.json", Basecamp::Links::BookmarkLink, /not for account 999/)
    assert_refused("#{API}/9990/my/bookmarks/abc.json")
    assert_refused("#{API}/my/bookmarks/abc.json")
    assert_refused("#{API}/")
    assert_refused(API)
  end

  def test_a_link_of_another_kind_is_refused_by_its_path
    assert_refused("#{API}/999/my/unreads/abc.json", Basecamp::Links::BookmarkLink, /not a Bookmark link/)
    assert_refused(BOOKMARK, Basecamp::Links::UnreadLink, /not a Unread link/)
    assert_refused("#{API}/999/todos/1/completion.json", Basecamp::Links::SubtaskCompletionLink)
    assert_refused("#{API}/999/subtasks/1/completion.json", Basecamp::Links::TodoCompletionLink)
  end

  def test_a_link_value_of_another_kind_is_refused_even_when_its_path_fits
    unread = Basecamp::Links::UnreadLink.new(BOOKMARK)
    assert_refused(unread, Basecamp::Links::BookmarkLink, /UnreadLink was given where a Basecamp::Links::BookmarkLink/)
    # The explicit conversion is accepted.
    assert_equal BOOKMARK, validate(Basecamp::Links::BookmarkLink.new(unread.to_s))
  end

  def test_a_star_matches_exactly_one_non_empty_segment
    completion = Basecamp::Links::TodoCompletionLink
    assert_equal "#{API}/999/todos/456/completion.json", validate("#{API}/999/todos/456/completion.json", completion)
    assert_refused("#{API}/999/todos//completion.json", completion)
    assert_refused("#{API}/999/todos/4/5/completion.json", completion)
    assert_refused("#{API}/999/todos/completion.json", completion)
    assert_refused("#{API}/999/my/bookmarks/", Basecamp::Links::BookmarkLink)
    assert_refused("#{API}/999/my/bookmarks/a/b", Basecamp::Links::BookmarkLink)
  end

  def test_json_is_optional_on_the_last_segment_only
    subscription = Basecamp::Links::SubscriptionLink
    assert_equal "#{API}/999/buckets/5/recordings/42/subscription",
      validate("#{API}/999/buckets/5/recordings/42/subscription", subscription)
    assert_equal "#{API}/999/buckets/5/recordings/42/subscription.json",
      validate("#{API}/999/buckets/5/recordings/42/subscription.json", subscription)
    assert_refused("#{API}/999/buckets/5/recordings/42/subscription.jsonx", subscription)
    assert_refused("#{API}/999/buckets/5/recordings/42/subscription.json.json", subscription)
    # Not on an inner segment: "my.json/bookmarks/*" is not "my/bookmarks/*".
    assert_refused("#{API}/999/my.json/bookmarks/abc")
    assert_refused("#{API}/999/todos/456.json/completion.json", Basecamp::Links::SubtaskCompletionLink)
  end

  def test_a_last_segment_of_json_alone_matches_nothing
    assert_refused("#{API}/999/my/bookmarks/.json")
    assert_refused("#{API}/999/todos/1/.json", Basecamp::Links::TodoCompletionLink)
    # Nor does a wildcard segment that is only the extension.
    assert_refused("#{API}/999/todos/.json/completion.json", Basecamp::Links::TodoCompletionLink)
    assert_refused("#{API}/999/subtasks/.json/completion", Basecamp::Links::SubtaskCompletionLink)
    assert_equal "#{API}/999/my/bookmarks/x.json", validate("#{API}/999/my/bookmarks/x.json")
  end

  def test_the_suffix_is_never_matched_over_the_account_segment
    # "stars" is the whole suffix: the account segment cannot stand in for any of it.
    assert_equal "#{API}/999/buckets/5/stars.json", validate("#{API}/999/buckets/5/stars.json", Basecamp::Links::StarLink)
    assert_equal "#{API}/999/stars", validate("#{API}/999/stars", Basecamp::Links::StarLink)
    assert_refused("#{API}/999", Basecamp::Links::StarLink)
    assert_refused("#{API}/999/bookmarks/abc", Basecamp::Links::BookmarkLink, nil, account_id: "my")
  end

  def test_an_app_host_link_moves_to_the_api_origin_with_its_path_kept
    assert_equal "#{API}/999/buckets/5/recordings/42/subscription",
      validate("https://3.basecamp.com/999/buckets/5/recordings/42/subscription", Basecamp::Links::SubscriptionLink)
    assert_refused("https://3.basecamp.com/999/buckets/5/recordings/42/subscription?x=1", Basecamp::Links::SubscriptionLink)
    assert_equal "#{API}/999/my/bookmarks/abc",
      validate("https://3.BASECAMP.com:443/999/my/bookmarks/abc")
  end

  def test_the_app_host_rewrite_still_checks_account_and_kind
    assert_refused("https://3.basecamp.com/1234/my/bookmarks/abc", Basecamp::Links::BookmarkLink, /account/)
    assert_refused("https://3.basecamp.com/999/my/unreads/abc", Basecamp::Links::BookmarkLink, /Bookmark/)
  end

  def test_only_the_app_origin_of_the_base_url_is_rewritten
    assert_refused("https://evil.basecamp.com/999/my/bookmarks/abc", Basecamp::Links::BookmarkLink, /origin/)
    assert_refused("https://4.basecamp.com/999/my/bookmarks/abc")
    assert_refused("http://3.basecamp.com/999/my/bookmarks/abc", Basecamp::Links::BookmarkLink, /origin/)
    assert_refused("https://3.basecamp.com:8443/999/my/bookmarks/abc")
    assert_refused("https://basecamp.com/999/my/bookmarks/abc")
  end

  def test_app_origin
    assert_equal "https://3.basecamp.com", Basecamp::LinkValidation.app_origin("https://3.basecampapi.com")
    assert_equal "https://3.basecamp.com", Basecamp::LinkValidation.app_origin("https://3.BasecampAPI.com/")
    assert_equal "https://3.basecamp.com", Basecamp::LinkValidation.app_origin("http://3.basecampapi.com")
    assert_nil Basecamp::LinkValidation.app_origin("http://localhost:3000")
    assert_nil Basecamp::LinkValidation.app_origin("https://a.b.basecampapi.com")
    assert_nil Basecamp::LinkValidation.app_origin("https://basecampapi.com")
    assert_nil Basecamp::LinkValidation.app_origin("https://3.basecampapi.com.evil.example")
    assert_nil Basecamp::LinkValidation.app_origin("::not a url")
  end

  def test_a_localhost_base_has_no_app_origin_to_rewrite
    assert_refused("https://3.basecamp.com/999/my/bookmarks/abc", Basecamp::Links::BookmarkLink, /origin/,
      base_url: "http://localhost:3000")
  end
end
