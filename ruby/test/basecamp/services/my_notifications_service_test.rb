# frozen_string_literal: true

# Tests for the MyNotificationsService (generated from OpenAPI spec)

require "test_helper"

class MyNotificationsServiceTest < Minitest::Test
  include TestHelper

  def setup
    @account = create_account_client(account_id: "12345")
  end

  def test_get_bubble_ups
    bubble_ups = [
      {
        "id" => 2,
        "created_at" => "2026-07-21T00:01:43.009Z",
        "updated_at" => "2026-07-21T00:01:43.031Z",
        "section" => "bubbles",
        "unread_count" => 0,
        "read_at" => "2026-07-21T00:01:43.031Z",
        "title" => "We won Leto!",
        "type" => "Message",
        "bucket_name" => "The Leto Laptop"
      },
      {
        "id" => 3,
        "created_at" => "2026-07-21T00:02:00.000Z",
        "updated_at" => "2026-07-21T00:02:00.000Z",
        "section" => "bubbles",
        "unread_count" => 1,
        "title" => "Scheduled follow-up",
        "type" => "Todo",
        "bubble_up_at" => "2026-08-01T00:00:00Z"
      }
    ]

    stub_get("/12345/my/readings/bubble_ups.json", response_body: bubble_ups)

    result = @account.my_notifications.get_bubble_ups.to_a

    assert_kind_of Array, result
    assert_equal 2, result.length
    assert_equal 2, result[0]["id"]
    assert_equal "We won Leto!", result[0]["title"]
    assert_equal "Message", result[0]["type"]
    assert_equal "2026-08-01T00:00:00Z", result[1]["bubble_up_at"]
  end

  def test_get_bubble_ups_propagates_not_found
    stub_get("/12345/my/readings/bubble_ups.json", response_body: "", status: 404)

    assert_raises(Basecamp::NotFoundError) do
      @account.my_notifications.get_bubble_ups.to_a
    end
  end

  def test_mark_readable_unread_posts_and_accepts_an_empty_200
    stub = stub_request(:post, "https://3.basecampapi.com/12345/my/unreads/BAh7--9f8e.json").to_return(status: 200, body: "")

    assert_nil @account.my_notifications.mark_readable_unread(readable_sgid: "BAh7--9f8e")
    assert_requested stub, times: 1
  end

  def test_mark_readable_unread_raises_on_404
    stub_request(:post, "https://3.basecampapi.com/12345/my/unreads/gone.json")
      .to_return(status: 404, body: { "error" => "Not found" }.to_json, headers: { "Content-Type" => "application/json" })

    assert_raises(Basecamp::NotFoundError) do
      @account.my_notifications.mark_readable_unread(readable_sgid: "gone")
    end
  end

  def test_mark_readable_read_deletes_and_accepts_an_empty_200
    stub = stub_request(:delete, "https://3.basecampapi.com/12345/my/unreads/BAh7--9f8e.json").to_return(status: 200, body: "")

    assert_nil @account.my_notifications.mark_readable_read(readable_sgid: "BAh7--9f8e")
    assert_requested stub, times: 1
  end

  def test_mark_readable_read_raises_on_403
    stub_request(:delete, "https://3.basecampapi.com/12345/my/unreads/x.json")
      .to_return(status: 403, body: { "error" => "Forbidden" }.to_json, headers: { "Content-Type" => "application/json" })

    assert_raises(Basecamp::ForbiddenError) do
      @account.my_notifications.mark_readable_read(readable_sgid: "x")
    end
  end
end
