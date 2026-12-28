# frozen_string_literal: true

require "test_helper"

# Fields BC3 serves on chat lines, comments and Docs & Files items, read
# through the generated services and into the generated types.
class ServedReadsTest < Minitest::Test
  include TestHelper

  def setup
    @account = create_account_client(account_id: "12345")
  end

  def test_comments_list_carries_boosts_and_replies
    assert_boosts_and_replies load_fixture("comments/replies_list.json"),
      title: "Re: We won Leto!", type: Basecamp::Types::RecordingType::COMMENT
  end

  # title and type are optional, and BC3 sent neither before #15104.
  def test_comments_list_reads_an_original_without_title_and_type
    comments = load_fixture("comments/replies_list.json")
    comments[1]["original"] = comments[1]["original"].except("title", "type")

    assert_boosts_and_replies comments, title: nil, type: nil
  end

  def test_a_comment_without_boosts_or_an_original
    stub_get("/12345/comments/1.json", response_body: load_fixture("comments/get.json"))

    comment = Basecamp::Types::Comment.new(@account.comments.get(comment_id: 1))

    assert_equal [ nil ] * 4, [ comment.boosts, comment.original_id, comment.excerpt, comment.original ]
  end

  def test_chat_lines_carry_uuid_and_file_fields
    stub_get("/12345/chats/1/lines.json", response_body: load_fixture("campfires/gallery_lines.json"))

    lines = @account.campfires.list_lines(campfire_id: 1).map { |line| Basecamp::Types::CampfireLine.new(line) }
    gallery, _text, reply = lines

    assert_equal [ "gallery-4f1c", nil, "reply-9b2e" ], lines.map(&:uuid)
    assert_equal "Leto hinges", gallery.title

    picture, video, table = gallery.attachments
    assert_equal [ 204800, 1024, 768, "sample-key-hinge", true, nil ], file_fields(picture)
    assert_equal [ 5242880, nil, nil, "sample-key-demo", true, true ], file_fields(video)
    assert_equal [ 512, nil, nil, "sample-key-parts", false, nil ], file_fields(table)
    assert_equal "https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/full", picture.preview_url
    assert_equal "https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/card", picture.thumbnail_url
    assert_equal "sample-key-hinge", reply.original.attachments.first.key
  end

  def test_a_chat_line_without_uuid_or_file_fields
    stub_get("/12345/chats/1/lines/2.json", response_body: load_fixture("campfires/upload_line_get.json"))

    line = Basecamp::Types::CampfireLine.new(@account.campfires.get_line(campfire_id: 1, line_id: 2))

    assert_nil line.uuid
    assert_equal [ 1048576, nil, nil, nil, nil, nil ], file_fields(line.attachments.first)
  end

  def test_docs_and_files_items_carry_color
    assert_color "vaults", "blue", Basecamp::Types::Vault, vault_id: 1
    assert_color "documents", "green", Basecamp::Types::Document, document_id: 1
    assert_color "uploads", "orange", Basecamp::Types::Upload, upload_id: 1
    assert_color "cloud_files", "aqua", Basecamp::Types::CloudFile, method: :get_cloud_file, cloud_file_id: 1
    assert_color "google_documents", "purple", Basecamp::Types::GoogleDocument, method: :get_google_document, google_document_id: 1
  end

  def test_everything_files_carry_color
    stub_get("/12345/files.json", response_body: load_fixture("everything/files.json"))

    files = @account.everything.get_everything_files.to_a

    assert_equal [ "orange", nil, nil ], files.map { |file| Basecamp::Types::EverythingFile.new(file).color }
  end

  def test_an_attached_file_carries_its_previews
    stub_get("/12345/files.json", response_body: load_fixture("everything/files.json"))

    upload, _document, attached = @account.everything.get_everything_files.map { |file| Basecamp::Types::EverythingFile.new(file) }

    assert_equal [ nil, nil, nil ], [ upload.previewable, upload.preview_url, upload.thumbnail_url ]
    assert_equal \
      [ true, "https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/full", "https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/card" ],
      [ attached.previewable, attached.preview_url, attached.thumbnail_url ]
  end

  def test_a_file_in_a_todos_notes_carries_its_caption
    stub_get("/12345/todos/1.json", response_body: load_fixture("todos/get.json"))

    todo = Basecamp::Types::Todo.new(@account.todos.get(todo_id: 1))

    assert_equal [ "The locator board, front side", nil ], todo.description_attachments.map(&:caption)
  end

  def test_chat_lines_carry_sound_picture_and_language
    stub_get("/12345/chats/1/lines.json", response_body: load_fixture("campfires/play_and_code_lines.json"))

    play, code = @account.campfires.list_lines(campfire_id: 1).map { |line| Basecamp::Types::CampfireLine.new(line) }

    assert_equal [ "https://3.basecamp.com/sounds/nyan.mp3", "https://3.basecamp.com/images/nyan.gif", nil, nil ],
      [ play.sound_url, play.image_url, play.content, play.language ]
    assert_equal [ nil, nil, "ruby" ], [ play.original.sound_url, play.original.image_url, play.original.language ]
    assert_equal [ nil, nil, "ruby" ], [ code.sound_url, code.image_url, code.language ]
    assert_equal [ "https://3.basecamp.com/sounds/trombone.mp3", "https://3.basecamp.com/images/trombone.gif" ],
      [ code.original.sound_url, code.original.image_url ]
  end

  def test_a_personal_agent_carries_its_boss
    stub_get("/12345/people/1.json", response_body: load_fixture("people/get-personal-agent.json"))

    boss = Basecamp::Types::Person.new(@account.people.get(person_id: 1)).boss

    assert_equal [ 1049715915, "Victor Cooper" ], [ boss.id, boss.name ]
  end

  def test_a_message_found_by_search_carries_its_category
    stub_get("/12345/search.json?q=leto", response_body: load_fixture("search/results.json"))

    message, todo = @account.search.search(q: "leto").first(2).map { |result| Basecamp::Types::SearchResult.new(result) }

    assert_equal [ 1069479340, "Announcement" ], [ message.category.id, message.category.name ]
    assert_nil todo.category
  end

  def test_a_card_table_carries_its_stream_name
    fixture = load_fixture("cards/card_table.json")
    stub_get("/12345/card_tables/1.json", response_body: fixture)

    assert_equal fixture["signed_stream_name"],
      Basecamp::Types::CardTable.new(@account.card_tables.get(card_table_id: 1)).signed_stream_name
  end

  private
    def assert_boosts_and_replies(body, title:, type:)
      stub_get("/12345/recordings/1/comments.json", response_body: body)

      boosted, reply, orphan = @account.comments.list(recording_id: 1).map { |comment| Basecamp::Types::Comment.new(comment) }

      assert_equal 2, boosted.boosts.length
      assert_equal "Victor Cooper", boosted.boosts.first.booster.name
      assert_equal [ nil ] * 3, [ boosted.original_id, boosted.excerpt, boosted.original ]

      assert_equal [], reply.boosts
      assert_equal [ boosted.id, "Super excited to get going!" ], [ reply.original_id, reply.excerpt ]
      original = reply.original
      assert_instance_of Basecamp::Types::CommentOriginal, original
      assert_equal "active", original.status
      assert_equal [ boosted.id, boosted.created_at, boosted.url, boosted.app_url, boosted.content, boosted.creator.name ],
        [ original.id, original.created_at, original.url, original.app_url, original.content, original.creator.name ]
      assert_equal({ title: title, type: type }, { title: original.title, type: original.type })
      assert_equal 1, original.content_attachments.length

      assert_equal [ 1069479370, "Great job" ], [ orphan.original_id, orphan.excerpt ]
      assert_nil orphan.original
    end

    def file_fields(file)
      [ file.byte_size, file.width, file.height, file.key, file.previewable, file.processing_preview ]
    end

    def assert_color(service, color, type, method: :get, **id)
      fixture = load_fixture("#{service}/get.json")

      [ [ fixture, color ], [ fixture.merge("color" => nil), nil ], [ fixture.except("color"), nil ] ].each do |body, expected|
        stub_get("/12345/#{service}/1.json", response_body: body)
        read = type.new(@account.public_send(service).public_send(method, **id)).color
        expected.nil? ? assert_nil(read) : assert_equal(expected, read)
      end
    end
end
