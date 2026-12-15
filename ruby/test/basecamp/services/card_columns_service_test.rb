# frozen_string_literal: true

# Tests for the CardColumnsService (generated from OpenAPI spec)
#
# Note: Generated services are spec-conformant:
# - Single-resource paths carry .json (get, update)

require "test_helper"

class CardColumnsServiceTest < Minitest::Test
  include TestHelper

  def setup
    @account = create_account_client(account_id: "12345")
  end

  def sample_column(id: 1, title: "To Do")
    {
      "id" => id,
      "title" => title,
      "description" => "Tasks to be done",
      "color" => "white",
      "cards_count" => 5
    }
  end

  def test_get_column
    # Generated service: /card_tables/columns/{id}.json
    stub_get("/12345/card_tables/columns/200.json", response_body: sample_column(id: 200))

    column = @account.card_columns.get(column_id: 200)

    assert_equal 200, column["id"]
    assert_equal "To Do", column["title"]
  end

  def test_get_column_carries_comment_count
    stub_get("/12345/card_tables/columns/200.json", response_body: load_fixture("cards/column.json"))

    column = @account.card_columns.get(column_id: 200)

    assert_equal 3, column["comment_count"]
    assert_equal 3, Basecamp::Types::CardColumn.new(column).comment_count
  end

  def test_create_column
    new_column = sample_column(id: 999, title: "In Review")
    stub_post("/12345/card_tables/200/columns.json", response_body: new_column)

    column = @account.card_columns.create(
      card_table_id: 200,
      title: "In Review",
      description: "Waiting for review"
    )

    assert_equal 999, column["id"]
    assert_equal "In Review", column["title"]
  end

  def test_update_column
    # Generated service: /card_tables/columns/{id}.json
    updated_column = sample_column(id: 200, title: "Updated Title")
    stub_put("/12345/card_tables/columns/200.json", response_body: updated_column)

    column = @account.card_columns.update(
      column_id: 200,
      title: "Updated Title",
      description: "New description"
    )

    assert_equal "Updated Title", column["title"]
  end

  def test_move_column
    stub_post("/12345/card_tables/200/moves.json", response_body: {})

    result = @account.card_columns.move(
      card_table_id: 200,
      source_id: 300,
      target_id: 200,
      position: 1
    )

    assert_nil result
  end

  def test_set_color
    colored_column = sample_column(id: 200)
    colored_column["color"] = "blue"
    stub_put("/12345/buckets/999/card_tables/columns/200/color.json", response_body: colored_column)

    column = @account.card_columns.set_color(bucket_id: 999, column_id: 200, color: "blue")

    assert_equal "blue", column["color"]
  end

  def test_enable_on_hold
    column_with_hold = sample_column(id: 200)
    column_with_hold["on_hold"] = {
      "id" => 9999, "status" => "active", "inherits_status" => true,
      "title" => "On hold", "created_at" => "2024-01-15T10:00:00Z",
      "updated_at" => "2024-01-15T10:00:00Z", "cards_count" => 0,
      "cards_url" => "https://3.basecampapi.com/12345/card_tables/lists/9999/cards.json"
    }
    stub_post("/12345/buckets/999/card_tables/columns/200/on_hold.json", response_body: column_with_hold)

    column = @account.card_columns.enable_on_hold(bucket_id: 999, column_id: 200)

    assert_equal 9999, column["on_hold"]["id"]
    assert_equal "active", column["on_hold"]["status"]
  end

  def test_disable_on_hold
    column_without_hold = sample_column(id: 200)
    stub_request(:delete, "https://3.basecampapi.com/12345/buckets/999/card_tables/columns/200/on_hold.json")
      .to_return(status: 200, body: column_without_hold.to_json, headers: { "Content-Type" => "application/json" })

    column = @account.card_columns.disable_on_hold(bucket_id: 999, column_id: 200)

    assert_nil column["on_hold"]
  end
end
