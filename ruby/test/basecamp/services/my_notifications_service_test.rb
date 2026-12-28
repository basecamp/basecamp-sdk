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

  def test_previewable_attachments
    stub_get("/12345/my/readings.json", response_body: load_fixture("my_notifications/get.json"))

    logo, video = @account.my_notifications.get_my_notifications["unreads"].first["previewable_attachments"]

    assert_equal [ "The new logo", 1281, true ], logo.values_at("caption", "byte_size", "previewable")
    assert_match %r{/download/company-logo.png\z}, logo["download_url"]
    assert_match %r{/previews/full\z}, logo["preview_url"]
    assert_match %r{/previews/card\z}, logo["thumbnail_url"]
    assert_nil video.fetch("caption")
    assert_equal true, video["processing_preview"]
  end

  def test_previewable_attachment_type
    logo, video = load_fixture("my_notifications/get.json")["unreads"].first["previewable_attachments"]
      .map { |a| Basecamp::Types::PreviewableAttachment.new(a) }

    assert_equal [ "The new logo", 1281, true ], [ logo.caption, logo.byte_size, logo.previewable ]
    assert_match %r{/download/company-logo.png\z}, logo.download_url
    assert_match %r{/previews/full\z}, logo.preview_url
    assert_match %r{/previews/card\z}, logo.thumbnail_url
    assert_equal logo.sgid, logo.attachable_sgid
    assert_match %r{/attachments/#{logo.sgid}.json\z}, logo.status_url
    assert_equal "c0ffeec0ffeec0ffeec0ffeec0ffeec0ffeec0ff", logo.key
    assert_nil logo.processing_preview
    assert_nil video.caption
    assert_equal true, video.processing_preview
  end

  def test_settings_without_a_snooze
    stub_get("/12345/my/notifications.json", response_body: load_fixture("my_notifications/settings.json"))

    settings = @account.my_notifications.get_my_notification_settings

    assert_equal [ "on", false, true ], settings.values_at("state", "hide_badge_counts", "sort_pings_first")
    assert_not settings.key?("refresh_at")
  end

  def test_settings_while_snoozed
    stub_get("/12345/my/notifications.json", response_body: load_fixture("my_notifications/settings_snoozed.json"))

    settings = @account.my_notifications.get_my_notification_settings

    assert_equal [ "snoozed", 5400, "2026-12-01T15:30:00.000Z" ], settings.values_at("state", "refresh_in", "refresh_at")
  end

  def test_settings_raises_on_401
    stub_request(:get, "https://3.basecampapi.com/12345/my/notifications.json").to_return(status: 401)

    assert_raises(Basecamp::AuthError) { @account.my_notifications.get_my_notification_settings }
  end

  def test_update_settings_raises_on_400
    stub_request(:put, "https://3.basecampapi.com/12345/my/notifications.json")
      .to_return(status: 400, body: { status: 400, error: "Bad Request" }.to_json, headers: { "Content-Type" => "application/json" })

    error = assert_raises(Basecamp::ValidationError) do
      @account.my_notifications.update_my_notification_settings(sort_pings_first: true)
    end

    assert_equal 400, error.http_status
  end

  def test_update_settings_sends_false
    stub = stub_request(:put, "https://3.basecampapi.com/12345/my/notifications.json")
      .with(body: { "sort_pings_first" => false }.to_json)
      .to_return(status: 200, body: load_fixture("my_notifications/settings_snoozed.json").to_json, headers: { "Content-Type" => "application/json" })

    settings = @account.my_notifications.update_my_notification_settings(sort_pings_first: false)

    assert_equal false, settings["sort_pings_first"]
    assert_requested stub, times: 1
  end

  def test_enable_my_notifications_posts_and_returns_the_settings
    stub = stub_request(:post, "https://3.basecampapi.com/12345/my/notifications.json")
      .to_return(status: 200, body: load_fixture("my_notifications/settings.json").to_json, headers: { "Content-Type" => "application/json" })

    settings = @account.my_notifications.enable_my_notifications

    assert_equal "on", settings["state"]
    assert_requested stub, times: 1
  end

  def test_disable_my_notifications_deletes_and_decodes_the_200_body
    stub = stub_request(:delete, "https://3.basecampapi.com/12345/my/notifications.json")
      .to_return(status: 200, body: load_fixture("my_notifications/settings_off.json").to_json, headers: { "Content-Type" => "application/json" })

    settings = @account.my_notifications.disable_my_notifications

    assert_equal [ "off_by_choice", true ], settings.values_at("state", "sort_pings_first")
    assert_requested stub, times: 1
  end

  def test_enable_my_notifications_raises_on_403
    stub_request(:post, "https://3.basecampapi.com/12345/my/notifications.json").to_return(status: 403)

    assert_raises(Basecamp::ForbiddenError) { @account.my_notifications.enable_my_notifications }
  end

  def test_disable_my_notifications_raises_on_403
    stub_request(:delete, "https://3.basecampapi.com/12345/my/notifications.json").to_return(status: 403)

    assert_raises(Basecamp::ForbiddenError) { @account.my_notifications.disable_my_notifications }
  end

  def test_snooze_my_notifications_sends_the_duration
    [ 5400, 0 ].each do |duration|
      stub = stub_request(:put, "https://3.basecampapi.com/12345/my/notifications/snooze.json")
        .with(body: { "duration" => duration }.to_json)
        .to_return(status: 200, body: load_fixture("my_notifications/settings_snoozed.json").to_json, headers: { "Content-Type" => "application/json" })

      settings = @account.my_notifications.snooze_my_notifications(duration: duration)

      assert_equal [ "snoozed", 5400 ], settings.values_at("state", "refresh_in")
      assert_requested stub, times: 1
    end
  end

  def test_snooze_my_notifications_raises_on_403
    stub_request(:put, "https://3.basecampapi.com/12345/my/notifications/snooze.json").to_return(status: 403)

    assert_raises(Basecamp::ForbiddenError) { @account.my_notifications.snooze_my_notifications(duration: 3600) }
  end

  # The shared fixture carries the two fields the spec used to leave out:
  # icon_type on every reading and avatar_url on a ping.
  def test_my_notifications_passes_icon_type_and_ping_avatar_url_through
    stub_get("/12345/my/readings.json", response_body: load_fixture("my_notifications/get.json"))

    message, event, direct, group = @account.my_notifications.get_my_notifications["unreads"]

    assert_equal "message", message["icon_type"]
    assert_not message.key?("avatar_url")
    assert_equal [ "Event", "todo_scheduled" ], event.values_at("type", "icon_type")
    assert_equal "chat", direct["icon_type"]
    assert_equal direct["participants"].first["avatar_url"], direct["avatar_url"]
    assert_equal true, group["named"]
    assert_equal group["image_url"], group["avatar_url"]
  end

  def test_link_announcement_keeps_its_external_url
    fixture = load_fixture("my_notifications/get.json")
    stub_get("/12345/my/readings.json", response_body: fixture)
    stub_get("/12345/my/readings/bubble_ups.json", response_body: fixture["bubble_ups"])

    lists = [
      @account.my_notifications.get_my_notifications["bubble_ups"],
      @account.my_notifications.get_bubble_ups.to_a
    ]

    lists.each do |message, link|
      assert_equal [ "Bulletin", "https://37signals.com/" ], link.values_at("type", "external_url")
      assert_not message.key?("external_url")
      assert_equal "https://37signals.com/", Basecamp::Types::Notification.new(link).external_url
      assert_nil Basecamp::Types::Notification.new(message).external_url
    end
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

  def test_get_my_unreads
    unreads = load_fixture("my_notifications/unreads.json")
    stub_get("/12345/my/unreads.json", response_body: unreads)

    assert_equal unreads, @account.my_notifications.get_my_unreads.to_a
  end

  def test_get_my_unreads_raises_on_403
    stub_get("/12345/my/unreads.json", response_body: "", status: 403)

    assert_raises(Basecamp::ForbiddenError) { @account.my_notifications.get_my_unreads }
  end
end
