//! Fields Basecamp sends that the types once dropped: a card column's `comment_count`, what a
//! search result takes from each recordable's own partial, a chat line's `uuid` and file fields,
//! a comment's boosts and the comment it replies to, and Docs & Files colors.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use basecamp_sdk::generated::types::{
    CampfireLine, CardColumn, CardTable, CloudFile, Comment, Document, EverythingFile,
    GoogleDocument, Person, RecordingStatus, RecordingType, SearchResult, Todo, Upload, Vault,
};
use serde::de::DeserializeOwned;
use serde_json::Value;

#[test]
fn a_card_column_carries_comment_count() {
    let column: CardColumn =
        serde_json::from_str(include_str!("../../../spec/fixtures/cards/column.json")).unwrap();
    assert_eq!(column.comment_count, Some(3));
}

#[test]
fn search_results_carry_each_recordables_own_fields() {
    let results: Vec<SearchResult> = serde_json::from_str(include_str!(
        "../../../spec/fixtures/search/recordable_results.json"
    ))
    .unwrap();
    let [all_day, timed, todo, todolist, folder, message] = &results[..] else {
        panic!("expected 6 results, got {}", results.len());
    };

    assert_eq!(all_day.all_day, Some(true));
    assert_eq!(all_day.starts_at.as_ref().unwrap().as_str(), "2026-12-08");
    assert_eq!(all_day.ends_at.as_ref().unwrap().as_str(), "2026-12-10");
    assert_eq!(timed.all_day, Some(false));
    assert_eq!(
        timed.starts_at.as_ref().unwrap().as_str(),
        "2026-12-09T15:00:00.000Z"
    );
    assert_eq!(
        (todo.completed, todolist.completed, folder.completed),
        (Some(true), Some(false), None)
    );
    assert_eq!(
        (
            folder.documents_count,
            folder.uploads_count,
            folder.vaults_count
        ),
        (Some(3), Some(12), Some(0))
    );
    assert_eq!(message.vaults_count, None);
    assert_eq!(
        (all_day.summary.as_deref(), timed.summary.as_deref()),
        (Some("Leto offsite"), Some("Leto review"))
    );
    assert_eq!(todolist.summary, None);
    assert_eq!(todolist.name.as_deref(), Some("Leto launch list"));
    assert_eq!(all_day.name, None);

    let attachments = message.attachments.as_ref().unwrap();
    assert_eq!(
        attachments[0].caption.as_deref(),
        Some("The hinge, exploded")
    );
    assert_eq!(attachments[1].caption.as_deref(), None);
}

fn check_boosts_and_replies(body: Value, title: Option<&str>, kind: Option<&RecordingType>) {
    let comments: Vec<Comment> = serde_json::from_value(body).unwrap();
    let [boosted, reply, orphan] = &comments[..] else {
        panic!("expected 3 comments, got {}", comments.len());
    };

    let boosts = boosted.boosts.as_ref().unwrap();
    assert_eq!(boosts.len(), 2);
    assert_eq!(
        boosts[0].booster.as_ref().unwrap().name,
        "Victor Cooper".into()
    );
    assert_eq!(boosted.original_id, None);
    assert_eq!(boosted.excerpt, None);
    assert_eq!(boosted.original, None);

    assert_eq!(reply.boosts.as_deref(), Some(&[][..]));
    assert_eq!(reply.original_id, Some(boosted.id));
    assert_eq!(
        reply.excerpt.as_deref(),
        Some("Super excited to get going!")
    );
    let original = reply.original.as_ref().unwrap();
    assert_eq!(original.id, boosted.id);
    assert_eq!(original.status, RecordingStatus::Active);
    assert_eq!(original.created_at, boosted.created_at);
    assert_eq!(original.url, boosted.url);
    assert_eq!(original.app_url, boosted.app_url);
    assert_eq!(original.content, boosted.content);
    assert_eq!(original.creator.name, boosted.creator.name);
    assert_eq!(original.title.as_deref(), title);
    assert_eq!(original.r#type.as_ref(), kind);
    assert_eq!(original.content_attachments.len(), 1);

    assert_eq!(orphan.original_id, Some(1_069_479_370));
    assert_eq!(orphan.excerpt.as_deref(), Some("Great job"));
    assert_eq!(orphan.original, None);
}

#[test]
fn comments_carry_boosts_and_replies() {
    let mut body: Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/comments/replies_list.json"
    ))
    .unwrap();
    check_boosts_and_replies(
        body.clone(),
        Some("Re: We won Leto!"),
        Some(&RecordingType::Comment),
    );

    // `title` and `type` are optional, and BC3 sent neither before #15104.
    let original = body[1]["original"].as_object_mut().unwrap();
    original.remove("title");
    original.remove("type");
    check_boosts_and_replies(body, None, None);
}

#[test]
fn a_comment_without_boosts_or_an_original() {
    let comment: Comment =
        serde_json::from_str(include_str!("../../../spec/fixtures/comments/get.json")).unwrap();
    assert_eq!(comment.boosts, None);
    assert_eq!(comment.original_id, None);
    assert_eq!(comment.excerpt, None);
    assert_eq!(comment.original, None);
}

#[test]
fn chat_lines_carry_uuid_and_file_fields() {
    let lines: Vec<CampfireLine> = serde_json::from_str(include_str!(
        "../../../spec/fixtures/campfires/gallery_lines.json"
    ))
    .unwrap();
    let uuids: Vec<_> = lines.iter().map(|line| line.uuid.as_deref()).collect();
    assert_eq!(uuids, [Some("gallery-4f1c"), None, Some("reply-9b2e")]);

    let files = lines[0].attachments.as_ref().unwrap();
    let fields: Vec<_> = files
        .iter()
        .map(|file| {
            (
                file.byte_size,
                file.width,
                file.height,
                file.key.as_deref(),
                file.previewable,
                file.processing_preview,
            )
        })
        .collect();
    assert_eq!(
        fields,
        [
            (
                Some(204_800),
                Some(1024),
                Some(768),
                Some("sample-key-hinge"),
                Some(true),
                None
            ),
            (
                Some(5_242_880),
                None,
                None,
                Some("sample-key-demo"),
                Some(true),
                Some(true)
            ),
            (
                Some(512),
                None,
                None,
                Some("sample-key-parts"),
                Some(false),
                None
            ),
        ]
    );
    assert_eq!(
        files[0].preview_url.as_deref(),
        Some("https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/full")
    );
    assert_eq!(
        files[0].thumbnail_url.as_deref(),
        Some("https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/card")
    );
    let original = lines[2].original.as_ref().unwrap();
    let quoted = original.attachments.as_ref().unwrap();
    assert_eq!(quoted[0].key.as_deref(), Some("sample-key-hinge"));
}

#[test]
fn a_chat_line_without_uuid_or_file_fields() {
    let line: CampfireLine = serde_json::from_str(include_str!(
        "../../../spec/fixtures/campfires/upload_line_get.json"
    ))
    .unwrap();
    assert_eq!(line.uuid, None);
    let file = &line.attachments.as_ref().unwrap()[0];
    assert_eq!(
        (file.width, file.height, file.previewable),
        (None, None, None)
    );
    assert_eq!(file.key, None);
}

fn check_color<T: DeserializeOwned>(fixture: &str, color: &str, read: fn(T) -> Option<String>) {
    let mut body: Value = serde_json::from_str(fixture).unwrap();
    let decode = |body: &Value| read(serde_json::from_value(body.clone()).unwrap());
    assert_eq!(decode(&body).as_deref(), Some(color));
    body["color"] = Value::Null;
    assert_eq!(decode(&body), None);
    body.as_object_mut().unwrap().remove("color");
    assert_eq!(decode(&body), None);
}

#[test]
fn docs_and_files_items_carry_color() {
    check_color::<Vault>(
        include_str!("../../../spec/fixtures/vaults/get.json"),
        "blue",
        |vault| vault.color,
    );
    check_color::<Document>(
        include_str!("../../../spec/fixtures/documents/get.json"),
        "green",
        |document| document.color,
    );
    check_color::<Upload>(
        include_str!("../../../spec/fixtures/uploads/get.json"),
        "orange",
        |upload| upload.color,
    );
    check_color::<CloudFile>(
        include_str!("../../../spec/fixtures/cloud_files/get.json"),
        "aqua",
        |file| file.color,
    );
    check_color::<GoogleDocument>(
        include_str!("../../../spec/fixtures/google_documents/get.json"),
        "purple",
        |document| document.color,
    );
}

#[test]
fn everything_files_carry_color() {
    let files: Vec<EverythingFile> =
        serde_json::from_str(include_str!("../../../spec/fixtures/everything/files.json")).unwrap();
    let colors: Vec<_> = files.iter().map(|file| file.color.as_deref()).collect();
    assert_eq!(colors, [Some("orange"), None, None]);
}

#[test]
fn an_attached_file_carries_its_previews() {
    let files: Vec<EverythingFile> =
        serde_json::from_str(include_str!("../../../spec/fixtures/everything/files.json")).unwrap();
    let previews = |file: &EverythingFile| {
        (
            file.previewable,
            file.preview_url.clone(),
            file.thumbnail_url.clone(),
        )
    };
    assert_eq!(previews(&files[0]), (None, None, None));
    let url = |size| {
        format!("https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/{size}")
    };
    assert_eq!(
        previews(&files[2]),
        (Some(true), Some(url("full")), Some(url("card")))
    );
}

#[test]
fn a_file_in_a_todos_notes_carries_its_caption() {
    let todo: Todo =
        serde_json::from_str(include_str!("../../../spec/fixtures/todos/get.json")).unwrap();
    let captions: Vec<_> = todo
        .description_attachments
        .iter()
        .map(|file| file.caption.as_deref())
        .collect();
    assert_eq!(captions, [Some("The locator board, front side"), None]);
}

#[test]
fn chat_lines_carry_sound_picture_and_language() {
    let lines: Vec<CampfireLine> = serde_json::from_str(include_str!(
        "../../../spec/fixtures/campfires/play_and_code_lines.json"
    ))
    .unwrap();
    let [play, code] = &lines[..] else {
        panic!("expected 2 lines, got {}", lines.len());
    };
    assert_eq!(
        play.sound_url.as_deref(),
        Some("https://3.basecamp.com/sounds/nyan.mp3")
    );
    assert_eq!(
        play.image_url.as_deref(),
        Some("https://3.basecamp.com/images/nyan.gif")
    );
    assert_eq!((&play.content, &play.language), (&None, &None));
    let original = play.original.as_ref().unwrap();
    assert_eq!(original.language.as_deref(), Some("ruby"));
    assert_eq!((&original.sound_url, &original.image_url), (&None, &None));
    assert_eq!(code.language.as_deref(), Some("ruby"));
    assert_eq!((&code.sound_url, &code.image_url), (&None, &None));
    let quoted = code.original.as_ref().unwrap();
    assert_eq!(
        quoted.sound_url.as_deref(),
        Some("https://3.basecamp.com/sounds/trombone.mp3")
    );
    assert_eq!(
        quoted.image_url.as_deref(),
        Some("https://3.basecamp.com/images/trombone.gif")
    );
}

#[test]
fn a_personal_agent_carries_its_boss() {
    let agent: Person = serde_json::from_str(include_str!(
        "../../../spec/fixtures/people/get-personal-agent.json"
    ))
    .unwrap();
    let boss = agent.boss.unwrap();
    assert_eq!(
        (boss.id, boss.name.expose()),
        (1_049_715_915, "Victor Cooper")
    );
}

#[test]
fn a_message_found_by_search_carries_its_category() {
    let results: Vec<SearchResult> =
        serde_json::from_str(include_str!("../../../spec/fixtures/search/results.json")).unwrap();
    assert_eq!(results[0].category.as_ref().unwrap().name, "Announcement");
    assert!(results[1].category.is_none());
}

#[test]
fn a_card_table_carries_its_stream_name() {
    let table: CardTable =
        serde_json::from_str(include_str!("../../../spec/fixtures/cards/card_table.json")).unwrap();
    assert_eq!(
        table.signed_stream_name.as_deref(),
        Some("InNhbXBsZS1jYXJkLXRhYmxlLXN0cmVhbSI=--sample-signature")
    );
}
