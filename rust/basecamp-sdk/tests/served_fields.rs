//! Fields Basecamp sends that the types once dropped: a card column's `comment_count`, and
//! what a search result takes from each recordable's own partial.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use basecamp_sdk::generated::types::{CardColumn, SearchResult};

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

    let attachments = message.attachments.as_ref().unwrap();
    assert_eq!(
        attachments[0].caption.as_deref(),
        Some("The hinge, exploded")
    );
    assert_eq!(attachments[1].caption.as_deref(), None);
}
