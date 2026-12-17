//! The typed values of SPEC §10: open enums (Open Enums) and dates (Date/Time Fields).
//!
//! Every enum value the `OpenAPI` document declares is driven from `openapi.json` itself, so
//! a value added to the spec is covered here the moment the crate is regenerated, and a
//! value that decoded as `Unknown` (the failure a bare round-trip would hide, since
//! `Unknown` re-encodes as sent too) fails by name.

#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;

use basecamp_sdk::generated::types::{
    AdmissionsPolicy, CreateProjectRequestContent, DevicePlatform, EmbedStatus, FilingStatus,
    FirstWeekDay, GoogleDocumentType, NotificationSettingsState, ProjectConstructionStatus,
    ProjectPurpose, ProjectStatus, RecordingStatus, RecordingType, RecurrenceFrequency,
    RecurrenceSchedule, TemplateAnchorKind,
};
use basecamp_sdk::types::{Date, DateTime, FlexibleTime};
use serde_json::{Value, json};

fn openapi() -> Value {
    let path = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../openapi.json");
    serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap()
}

// openapi.json writes each open enum as anyOf [{type, enum: known}, {type}] so generators
// outside this repo admit a new value; the known values are the first branch's.
fn declared(openapi: &Value, schema: &str) -> Vec<String> {
    let any_of = &openapi["components"]["schemas"][schema]["anyOf"];
    assert_eq!(
        any_of[1],
        json!({"type": "string"}),
        "{schema}: second branch must admit any string"
    );
    any_of[0]["enum"]
        .as_array()
        .unwrap_or_else(|| panic!("{schema} declares no enum"))
        .iter()
        .map(|value| value.as_str().unwrap().to_string())
        .collect()
}

/// Every declared value of `$ty` decodes as a known variant, spells itself back, round-trips
/// through serde, and lands on a variant no other value shares; its default is no declared
/// value.
macro_rules! every_value_is_known {
    ($openapi:expr, $checked:expr, $($ty:ident),+ $(,)?) => {$(
        let values = declared($openapi, stringify!($ty));
        let mut variants = BTreeSet::new();
        for value in &values {
            let decoded: $ty = serde_json::from_value(json!(value)).unwrap();
            assert!(
                !matches!(decoded, $ty::Unknown(_)),
                "{}: {value:?} decoded as Unknown",
                stringify!($ty)
            );
            assert_eq!(decoded, $ty::from(value.as_str()));
            assert_eq!(decoded, $ty::from(value.clone()));
            assert!(decoded.is_known(), "{}: {value:?} is not known", stringify!($ty));
            assert_eq!(decoded.as_str(), value);
            assert_eq!(decoded.to_string(), *value);
            assert_eq!(serde_json::to_value(&decoded).unwrap(), json!(value));
            assert!(
                variants.insert(format!("{decoded:?}")),
                "{}: {value:?} shares a variant with another value",
                stringify!($ty)
            );
        }
        assert_eq!(variants.len(), values.len());
        // The default is the empty unknown value, Go's zero value `""`: never a declared
        // value sent as if the caller had chosen it.
        assert_eq!($ty::default(), $ty::Unknown(String::new()), "{}", stringify!($ty));
        assert_eq!(serde_json::to_value($ty::default()).unwrap(), json!(""));
        assert!(!$ty::default().is_known());
        assert!(!$ty::from(String::from("not-a-declared-value")).is_known());
        $checked.insert(stringify!($ty).to_string());
    )+};
}

#[test]
fn every_declared_enum_value_decodes_as_its_own_known_variant() {
    let openapi = openapi();
    let mut checked = BTreeSet::new();
    every_value_is_known!(
        &openapi,
        checked,
        AdmissionsPolicy,
        DevicePlatform,
        EmbedStatus,
        FilingStatus,
        FirstWeekDay,
        GoogleDocumentType,
        NotificationSettingsState,
        ProjectConstructionStatus,
        ProjectPurpose,
        ProjectStatus,
        RecordingStatus,
        RecordingType,
        RecurrenceFrequency,
        TemplateAnchorKind,
    );
    // Every enum schema in the document is covered: one added to the spec without a line
    // here fails rather than going unchecked.
    let in_spec: BTreeSet<String> = openapi["components"]["schemas"]
        .as_object()
        .unwrap()
        .iter()
        .filter(|(_, schema)| schema.get("x-basecamp-open-enum").is_some())
        .map(|(name, _)| name.clone())
        .collect();
    assert_eq!(in_spec, checked);
}

#[test]
fn known_values_with_separators_decode_as_their_cases() {
    assert_eq!(
        RecordingType::from("Chat::Lines::Text"),
        RecordingType::ChatLinesText
    );
    assert_eq!(
        RecordingType::from("Kanban::Card"),
        RecordingType::KanbanCard
    );
    assert_eq!(
        RecordingType::from("Client::Approval::Response"),
        RecordingType::ClientApprovalResponse
    );
    assert_eq!(
        ProjectPurpose::from("company_hq"),
        ProjectPurpose::CompanyHq
    );
    assert_eq!(EmbedStatus::from("not_found"), EmbedStatus::NotFound);
    assert_eq!(ProjectStatus::from("archived"), ProjectStatus::Archived);
}

#[test]
fn an_unknown_value_decodes_and_re_encodes_as_sent() {
    for raw in ["Chat::Lines::Hologram", "kanban::card", "Kanban::Card ", ""] {
        let decoded: RecordingType = serde_json::from_value(json!(raw)).unwrap();
        assert_eq!(decoded, RecordingType::Unknown(raw.to_string()), "{raw:?}");
        assert_eq!(decoded.as_str(), raw);
        assert_eq!(serde_json::to_value(&decoded).unwrap(), json!(raw));
    }
    let decoded: ProjectStatus = serde_json::from_value(json!("frozen")).unwrap();
    assert_eq!(decoded, ProjectStatus::Unknown("frozen".into()));
    assert_eq!(serde_json::to_string(&decoded).unwrap(), r#""frozen""#);
    // Not a string at all is still a malformed body.
    assert!(serde_json::from_value::<ProjectStatus>(json!(7)).is_err());
}

#[test]
fn an_unknown_recurrence_frequency_decodes_in_the_model() {
    let schedule: RecurrenceSchedule = serde_json::from_value(json!({
        "frequency": "every_fortnight", "hour": 9, "minute": 30,
        "start_date": "2026-01-05", "days": null
    }))
    .expect("a schedule with an unknown frequency decodes");
    assert_eq!(
        schedule.frequency,
        RecurrenceFrequency::Unknown("every_fortnight".into())
    );
    let out = serde_json::to_value(&schedule).expect("re-encodes");
    assert_eq!(out["frequency"], json!("every_fortnight"));
}

#[test]
fn an_owned_unknown_string_is_kept_without_a_copy() {
    let raw = String::from("Chat::Lines::Hologram");
    let buffer = raw.as_ptr();
    let RecordingType::Unknown(kept) = RecordingType::from(raw) else {
        panic!("an undeclared value converted to a known variant");
    };
    assert_eq!(kept, "Chat::Lines::Hologram");
    assert_eq!(kept.as_ptr(), buffer, "the unknown value was re-allocated");
    assert_eq!(
        RecordingType::from(String::from("Kanban::Card")),
        RecordingType::KanbanCard
    );
}

#[test]
fn a_request_sends_the_raw_string_known_or_not() {
    let request = CreateProjectRequestContent {
        purpose: Some(ProjectPurpose::from("not_yet_a_purpose")),
        admissions: Some(AdmissionsPolicy::Team),
        ..CreateProjectRequestContent::new("Launch")
    };
    let body = serde_json::to_value(&request).unwrap();
    assert_eq!(body["purpose"], json!("not_yet_a_purpose"));
    assert_eq!(body["admissions"], json!("team"));
}

fn instant(raw: &str) -> DateTime {
    serde_json::from_value(json!(raw)).unwrap_or_else(|error| panic!("{raw:?}: {error}"))
}

#[test]
fn an_instant_decodes_with_or_without_a_fraction_and_with_z_or_an_offset() {
    let utc = instant("2022-10-28T08:23:58.169Z");
    assert_eq!(utc.as_millisecond(), 1_666_945_438_169);
    // The same moment with a numeric offset: the offset is applied, not dropped.
    assert_eq!(instant("2022-10-28T13:53:58.169+05:30"), utc);
    assert_eq!(
        instant("2022-10-28T08:23:58.169+05:30").as_millisecond(),
        1_666_945_438_169 - 19_800_000
    );
    let whole = instant("2022-11-22T17:56:27Z");
    assert_eq!(whole.as_millisecond(), 1_669_139_787_000);
    assert_eq!(instant("2022-11-22T12:56:27-05:00"), whole);
    // Re-encoding writes the moment in UTC, keeping the fraction it has.
    assert_eq!(
        serde_json::to_value(utc).unwrap(),
        json!("2022-10-28T08:23:58.169Z")
    );
    assert_eq!(
        serde_json::to_value(whole).unwrap(),
        json!("2022-11-22T17:56:27Z")
    );
    // A bare date is not an instant.
    assert!(serde_json::from_value::<DateTime>(json!("2022-10-28")).is_err());
}

#[test]
fn a_calendar_date_decodes_to_a_date_and_re_encodes_unchanged() {
    for raw in ["2024-02-29", "2022-01-01", "1999-12-31"] {
        let date: Date = serde_json::from_value(json!(raw)).unwrap();
        assert_eq!(serde_json::to_value(date).unwrap(), json!(raw));
    }
    let date: Date = serde_json::from_value(json!("2024-02-29")).unwrap();
    assert_eq!(date, Date::new(2024, 2, 29).unwrap());
    // Never a midnight instant: a timestamp is refused rather than read as some zone's day.
    assert!(serde_json::from_value::<Date>(json!("2024-02-29T00:00:00Z")).is_err());
    assert!(serde_json::from_value::<Date>(json!("2023-02-29")).is_err());
}

#[test]
fn a_date_or_instant_bound_is_kept_verbatim() {
    for raw in [
        "2016-06-01",
        "2016-06-01T10:00:00.000-05:00",
        "2016-06-01T15:00:00Z",
    ] {
        let bound: FlexibleTime = serde_json::from_value(json!(raw)).unwrap();
        assert_eq!(bound.as_str(), raw);
        assert_eq!(serde_json::to_value(&bound).unwrap(), json!(raw));
    }
}
