# frozen_string_literal: true

# urlOrigin "rejected" on a page read (SPEC §8 "Single-Page Reads", step 5).
# One request is all the old check asked, and a page sibling that hands the
# cross-origin next link back as its continuation makes exactly one, so it
# passed. A page read must raise; a walk only must not follow the link.
#
# Run: `bundle exec ruby url_origin_test.rb`

require "minitest/autorun"
require_relative "runner"

class UrlOriginTest < Minitest::Test
  PAGE_READ = ["pagination", "page-read", "cross-origin"].freeze
  WALK = ["security", "ssrf", "cross-origin", "pagination"].freeze

  def test_page_read_without_an_error_fails
    refute_nil UrlOrigin.check(PAGE_READ, "rejected", 1, false)
  end

  def test_page_read_with_an_error_passes
    assert_nil UrlOrigin.check(PAGE_READ, "rejected", 1, true)
  end

  def test_walk_without_an_error_still_passes
    assert_nil UrlOrigin.check(WALK, "rejected", 1, false)
  end

  def test_following_the_link_fails_either_way
    refute_nil UrlOrigin.check(WALK, "rejected", 2, true)
    refute_nil UrlOrigin.check(PAGE_READ, "rejected", 2, true)
  end
end
