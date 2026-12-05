# frozen_string_literal: true

require "test_helper"

class TodosetsServiceTest < Minitest::Test
  include TestHelper

  def setup
    @account = create_account_client(account_id: "12345")
  end

  def test_get
    response = {
      "id" => 1,
      "name" => "To-dos",
      "todolists_count" => 5,
      "completed_ratio" => "25/100"
    }

    stub_request(:get, %r{https://3\.basecampapi\.com/12345/todosets/\d+\.json})
      .to_return(status: 200, body: response.to_json, headers: { "Content-Type" => "application/json" })

    result = @account.todosets.get(todoset_id: 2)
    assert_equal "To-dos", result["name"]
    assert_equal 5, result["todolists_count"]
  end

  def test_get_reads_previews_hill_chart_and_app_todoslists_url
    response = load_fixture("todosets/get.json")
    stub_request(:get, "https://3.basecampapi.com/12345/todosets/1069479338.json")
      .to_return(status: 200, body: response.to_json, headers: { "Content-Type" => "application/json" })

    result = @account.todosets.get(todoset_id: 1069479338)

    assert_equal [ 1069479519, 1069479530 ], result["todolists"].map { |l| l["id"] }
    assert_equal "<div>Parts and wiring for the locator.</div>", result["todolists"][0]["description"]
    assert_nil result["todolists"][1]["description"]
    assert result["hill_chart_url"].end_with?("/todosets/1069479338/hill.json")
    assert result["app_todoslists_url"].end_with?("/todosets/1069479338/todolists")
    assert_not result.key?("app_todolists_url")
  end

  def test_get_raises_not_found
    stub_request(:get, "https://3.basecampapi.com/12345/todosets/999.json")
      .to_return(status: 404, body: { "error" => "Not found" }.to_json, headers: { "Content-Type" => "application/json" })

    assert_raises(Basecamp::NotFoundError) { @account.todosets.get(todoset_id: 999) }
  end
end
