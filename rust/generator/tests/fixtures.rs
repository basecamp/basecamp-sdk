//! Generator correctness: a small model with every shape the generator has to read is
//! rendered and compared against golden output, and the models it must refuse are refused.
//!
//! Regenerate the golden files with `UPDATE_FIXTURES=1 cargo test -p basecamp-sdk-generator`.

#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

fn fixtures() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures")
}

fn generate(root: &Path, output: &Path) -> std::process::Output {
    // `--verbs` points at the repository's own spec/generated-verbs.json rather
    // than a per-fixture copy. That declaration is the single source for the
    // HTTP methods every SDK generator emits (basecamp-sdk#925); copying it into
    // each fixture root would reintroduce, in the tests, exactly the duplicated
    // literal it exists to remove.
    let verbs = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../spec/generated-verbs.json");
    Command::new(env!("CARGO_BIN_EXE_basecamp-sdk-generator"))
        .arg("--root")
        .arg(root)
        .arg("--verbs")
        .arg(verbs)
        .arg("--output")
        .arg(output)
        .output()
        .expect("the generator runs")
}

fn files(root: &Path, directory: &Path) -> Vec<PathBuf> {
    let mut found = Vec::new();
    for entry in fs::read_dir(directory).unwrap() {
        let path = entry.unwrap().path();
        if path.is_dir() {
            found.extend(files(root, &path));
        } else {
            found.push(path.strip_prefix(root).unwrap().to_path_buf());
        }
    }
    found.sort();
    found
}

#[test]
fn the_mini_model_renders_the_golden_output() {
    let root = fixtures().join("mini");
    let expected = root.join("expected");
    let scratch = std::env::temp_dir().join(format!(
        "basecamp-sdk-generator-fixture-{}",
        std::process::id()
    ));
    let _ = fs::remove_dir_all(&scratch);
    let output = generate(&root, &scratch);
    assert!(
        output.status.success(),
        "{}",
        String::from_utf8_lossy(&output.stderr)
    );
    if std::env::var_os("UPDATE_FIXTURES").is_some() {
        let _ = fs::remove_dir_all(&expected);
        for relative in files(&scratch, &scratch) {
            let target = expected.join(&relative);
            fs::create_dir_all(target.parent().unwrap()).unwrap();
            fs::copy(scratch.join(&relative), target).unwrap();
        }
    }
    let rendered = files(&scratch, &scratch);
    assert_eq!(
        rendered,
        files(&expected, &expected),
        "the set of generated files"
    );
    for relative in rendered {
        let actual = fs::read_to_string(scratch.join(&relative)).unwrap();
        let golden = fs::read_to_string(expected.join(&relative)).unwrap();
        assert_eq!(
            actual,
            golden,
            "{} differs from its golden file",
            relative.display()
        );
    }
    let _ = fs::remove_dir_all(&scratch);
}

/// A copy of the mini model with one edit applied, in a scratch directory ready
/// to generate from. The single place that knows which files the mini model is
/// made of -- `refusal` and `acceptance` both build on it, so a fourth input
/// cannot reach one and miss the other.
fn prepared(
    edit: impl FnOnce(&mut serde_json::Value, &mut serde_json::Value),
    kind: &str,
) -> PathBuf {
    let root = std::env::temp_dir().join(format!(
        "basecamp-sdk-generator-{}-{}-{:?}-{}",
        kind,
        std::process::id(),
        std::thread::current().id(),
        rand_suffix()
    ));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(root.join("rust/generator")).unwrap();
    let mini = fixtures().join("mini");
    let mut openapi: serde_json::Value =
        serde_json::from_str(&fs::read_to_string(mini.join("openapi.json")).unwrap()).unwrap();
    let mut behavior: serde_json::Value =
        serde_json::from_str(&fs::read_to_string(mini.join("behavior-model.json")).unwrap())
            .unwrap();
    edit(&mut openapi, &mut behavior);
    fs::write(
        root.join("openapi.json"),
        serde_json::to_string_pretty(&openapi).unwrap(),
    )
    .unwrap();
    fs::write(
        root.join("behavior-model.json"),
        serde_json::to_string_pretty(&behavior).unwrap(),
    )
    .unwrap();
    fs::copy(
        mini.join("rust/generator/names.toml"),
        root.join("rust/generator/names.toml"),
    )
    .unwrap();
    root
}

/// Generated from an edit the generator must REFUSE; answers its stderr.
fn refusal(edit: impl FnOnce(&mut serde_json::Value, &mut serde_json::Value)) -> String {
    let root = prepared(edit, "refusal");
    let output = generate(&root, &root.join("out"));
    let stderr = String::from_utf8_lossy(&output.stderr).into_owned();
    let accepted = output.status.success();
    let _ = fs::remove_dir_all(&root);
    assert!(!accepted, "the generator should have refused");
    stderr
}

/// Generated from an edit the generator must ACCEPT; answers the file at
/// `relative`. The mirror of `refusal`, for edits where the question is what
/// was emitted rather than what was said. Cleanup happens before the assert so
/// a failure does not leave the scratch directory behind.
fn acceptance(
    edit: impl FnOnce(&mut serde_json::Value, &mut serde_json::Value),
    relative: &str,
) -> String {
    let root = prepared(edit, "acceptance");
    let out = root.join("out");
    let output = generate(&root, &out);
    let rendered = fs::read_to_string(out.join(relative)).ok();
    let stderr = String::from_utf8_lossy(&output.stderr).into_owned();
    let accepted = output.status.success();
    let _ = fs::remove_dir_all(&root);
    assert!(accepted, "the generator should have accepted: {stderr}");
    rendered.unwrap_or_else(|| panic!("{relative} was not generated"))
}

fn rand_suffix() -> u64 {
    use std::time::{SystemTime, UNIX_EPOCH};
    u64::try_from(
        SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap()
            .as_nanos(),
    )
    .unwrap_or(u64::MAX)
}

#[test]
fn an_unsupported_response_representation_fails_generation() {
    let stderr = refusal(|openapi, _| {
        openapi["paths"]["/{accountId}/widgets.json"]["get"]["responses"]["200"]["content"] =
            serde_json::json!({"text/html": {"schema": {"type": "string"}}});
    });
    assert!(
        stderr.contains("unsupported response representation"),
        "{stderr}"
    );
}

#[test]
fn a_method_name_collision_fails_generation() {
    let stderr = refusal(|openapi, behavior| {
        openapi["paths"]["/{accountId}/widgets.json"]["post"]["operationId"] =
            serde_json::json!("Widgets");
        openapi["paths"]["/{accountId}/buckets/{bucketId}/widgets/{widgetId}"]["put"]["operationId"] =
            serde_json::json!("GetWidgets");
        behavior["operations"]["Widgets"] = behavior["operations"]["CreateWidget"].clone();
        behavior["operations"]["GetWidgets"] = behavior["operations"]["ReplaceWidget"].clone();
    });
    assert!(
        stderr.contains("GetWidgets and Widgets both become Widgets::widgets"),
        "{stderr}"
    );
}

// SPEC §8, Single-Page Reads: a Link-paginated operation's page sibling is named after its
// walking method with `_page` appended. A sibling that would take a method name the service
// already uses is refused rather than emitted beside it, which would not compile, or in
// place of it, which would silently drop an operation.
#[test]
fn a_page_sibling_name_collision_fails_generation() {
    let stderr = refusal(|openapi, behavior| {
        openapi["paths"]["/{accountId}/widgets.json"]["post"]["operationId"] =
            serde_json::json!("ListWidgetsPage");
        behavior["operations"]["ListWidgetsPage"] = behavior["operations"]["CreateWidget"].clone();
    });
    assert!(
        stderr.contains(
            "ListWidgets's page sibling Widgets::list_widgets_page collides with ListWidgetsPage"
        ),
        "{stderr}"
    );
}

#[test]
fn a_wrapped_page_type_collision_fails_generation() {
    let stderr = refusal(|openapi, _| {
        openapi["components"]["schemas"]["GetWidgetProgressPage"] =
            openapi["components"]["schemas"]["GetWidgetProgressResponseContent"].clone();
        openapi["components"]["schemas"]["Widget"]["properties"]["progress"] =
            serde_json::json!({"$ref": "#/components/schemas/GetWidgetProgressPage"});
    });
    assert!(
        stderr.contains("GetWidgetProgress's page type GetWidgetProgressPage collides"),
        "{stderr}"
    );
}

#[test]
fn a_keyword_method_name_fails_generation() {
    let stderr = refusal(|openapi, behavior| {
        openapi["paths"]["/{accountId}/widgets.json"]["post"]["operationId"] =
            serde_json::json!("Move");
        behavior["operations"]["Move"] = behavior["operations"]["CreateWidget"].clone();
    });
    assert!(stderr.contains("Move becomes `move`"), "{stderr}");
}

#[test]
fn an_operation_missing_from_the_behavior_model_fails_generation() {
    let stderr = refusal(|openapi, _| {
        openapi["paths"]["/{accountId}/widgets.json"]["post"]["operationId"] =
            serde_json::json!("MintWidget");
    });
    assert!(
        stderr.contains("MintWidget is missing from behavior-model.json"),
        "{stderr}"
    );
}

#[test]
fn a_pagination_key_that_is_not_a_required_array_fails_generation() {
    let stderr = refusal(|openapi, _| {
        openapi["components"]["schemas"]["GetWidgetProgressResponseContent"]["properties"]["events"] =
            serde_json::json!({"type": "string"});
    });
    assert!(
        stderr.contains("GetWidgetProgress paginates over `events`, which is not an array"),
        "{stderr}"
    );
    let stderr = refusal(|openapi, _| {
        openapi["paths"]["/{accountId}/widgets/{widgetId}/progress.json"]["get"]["x-basecamp-pagination"]
            ["key"] = serde_json::json!("missing");
    });
    assert!(
        stderr.contains("GetWidgetProgress paginates over `missing`, which is not a member of GetWidgetProgressResponseContent"),
        "{stderr}"
    );
}

// The cursor-page mode: declared so the catalogue and behavior model describe
// the operation honestly, and generating no auto-pagination on purpose. A page
// carries its own opaque position, and the Link-following walk would flatten
// the pages and swallow every one of them -- leaving a crashed consumer with
// nothing to resume from. Before this, `style` was read only to reject
// anything that was not "link", so the mode the trait has always documented
// could not be spelled at all.
#[test]
fn the_cursor_style_generates_a_single_page_rather_than_a_flattening_walk() {
    let widgets = acceptance(
        |openapi, _| {
            openapi["paths"]["/{accountId}/widgets/{widgetId}/progress.json"]["get"]["x-basecamp-pagination"]
                ["style"] = serde_json::json!("cursor");
        },
        "services/widgets.rs",
    );

    assert!(
        widgets.contains("Result<GetWidgetProgressResponseContent, Error>"),
        "a cursor-page operation returns one page, not a Page<>: {widgets}"
    );
    assert!(
        !widgets.contains("Page<GetWidgetProgressResponseContent>"),
        "a cursor-page operation must not be wired into the Link-following paginator: {widgets}"
    );
}

// The key is the cursor style's one piece of unvalidated data: no emitter
// consumes it, only the catalogue carries it, so without an explicit check a
// typo would ship to consumers with nothing having read it. The link style has
// been refusing a bad key since before this mode existed; cursor must too.
#[test]
fn a_cursor_key_that_is_not_a_required_array_is_refused_like_a_link_key() {
    let stderr = refusal(|openapi, _| {
        let pagination = &mut openapi["paths"]["/{accountId}/widgets/{widgetId}/progress.json"]["get"]
            ["x-basecamp-pagination"];
        pagination["style"] = serde_json::json!("cursor");
        pagination["key"] = serde_json::json!("totally_not_a_member");
    });
    assert!(
        stderr.contains("paginates over `totally_not_a_member`"),
        "a cursor key must be checked against the response schema: {stderr}"
    );

    let stderr = refusal(|openapi, _| {
        openapi["paths"]["/{accountId}/widgets/{widgetId}/progress.json"]["get"]["x-basecamp-pagination"]
            ["style"] = serde_json::json!("cursor");
        openapi["components"]["schemas"]["GetWidgetProgressResponseContent"]["properties"]["events"] =
            serde_json::json!({"type": "string"});
    });
    assert!(
        stderr.contains("is not an array"),
        "a cursor key naming a non-array must be refused: {stderr}"
    );
}

// The catalogue is the half that is easy to get wrong: collapsing cursor into
// "no pagination" makes the shipped route table say a paginated operation
// answers once, which is the opposite of true.
#[test]
fn the_cursor_style_reaches_the_route_catalogue_as_cursor_not_as_none() {
    let routes = acceptance(
        |openapi, _| {
            openapi["paths"]["/{accountId}/widgets/{widgetId}/progress.json"]["get"]["x-basecamp-pagination"]
                ["style"] = serde_json::json!("cursor");
        },
        "routes.rs",
    );

    // Scoped to the one route the edit touched -- the fixture has another
    // Link-paginated operation and several unpaginated ones, so a whole-file
    // match would prove nothing.
    let route = routes
        .split("pub static ")
        .find(|block| block.starts_with("GET_WIDGET_PROGRESS:"))
        .expect("the edited route is in the catalogue");

    assert!(
        route.contains("Pagination::Cursor"),
        "the catalogue must name the cursor mode: {route}"
    );
    assert!(
        route.contains(r#"key: Some("events")"#),
        "the cursor entry must carry the page's items key: {route}"
    );
    assert!(
        !route.contains("Pagination::None"),
        "a cursor operation is paginated; the catalogue must not say it answers once: {route}"
    );
    assert!(
        !route.contains("Pagination::Link"),
        "a cursor operation must not be catalogued as a Link walk: {route}"
    );
}

#[test]
fn a_style_that_is_not_link_or_cursor_is_refused() {
    // Two cases that differ: "page" is a style the trait advertised for years
    // and nothing implemented, and a typo is what actually happens. Both must
    // fail loudly rather than read as "not paginated", which would ship a
    // method that silently never walks.
    for style in ["page", "linkk", "Link", ""] {
        let stderr = refusal(move |openapi, _| {
            openapi["paths"]["/{accountId}/widgets/{widgetId}/progress.json"]["get"]["x-basecamp-pagination"]
                ["style"] = serde_json::json!(style);
        });
        assert!(
            stderr.contains("unsupported pagination style"),
            "style {style:?} must be refused by name: {stderr}"
        );
    }
}

// The style is checked before the behavior model, so an unsupported style is
// reported as what it is rather than sending the reader off to regenerate a
// behavior model that was never the problem.
// A style key that is missing, null, or not a string at all. Python and Ruby
// cover these; Rust did not, and they are the spellings a hand-edit produces.
#[test]
fn a_style_that_is_absent_null_or_not_a_string_is_refused() {
    for style in [
        serde_json::Value::Null,
        serde_json::json!(7),
        serde_json::json!({}),
    ] {
        let stderr = refusal(move |openapi, _| {
            openapi["paths"]["/{accountId}/widgets/{widgetId}/progress.json"]["get"]["x-basecamp-pagination"]
                ["style"] = style;
        });
        assert!(
            stderr.contains("unsupported pagination style"),
            "a non-string style must be refused: {stderr}"
        );
    }

    let stderr = refusal(|openapi, _| {
        let pagination = openapi["paths"]["/{accountId}/widgets/{widgetId}/progress.json"]["get"]
            ["x-basecamp-pagination"]
            .as_object_mut()
            .expect("the fixture declares pagination");
        pagination.remove("style");
    });
    assert!(
        stderr.contains("unsupported pagination style"),
        "an absent style must be refused, not read as link: {stderr}"
    );
}

#[test]
fn an_unsupported_style_is_named_even_when_the_behavior_model_is_silent() {
    let stderr = refusal(|openapi, behavior| {
        openapi["paths"]["/{accountId}/widgets/{widgetId}/progress.json"]["get"]["x-basecamp-pagination"]
            ["style"] = serde_json::json!("page");
        behavior["operations"]["GetWidgetProgress"]["pagination"] = serde_json::Value::Null;
    });
    assert!(
        stderr.contains("unsupported pagination style"),
        "the style is the problem, not the behavior model: {stderr}"
    );
}

#[test]
fn shapes_the_generator_cannot_spell_are_refused() {
    let stderr = refusal(|openapi, _| {
        openapi["components"]["schemas"]["Widget"]["properties"]["width"]["type"] =
            serde_json::json!(["integer", "string"]);
    });
    assert!(
        stderr.contains("width: a union of integer and string has no Rust type"),
        "{stderr}"
    );
    let stderr = refusal(|openapi, _| {
        openapi["components"]["schemas"]["Widget"]["properties"]["parent"] = serde_json::json!({"oneOf": [{"$ref": "#/components/schemas/Owner"}, {"type": "string"}]});
    });
    assert!(
        stderr.contains("parent: oneOf has no Rust shape"),
        "{stderr}"
    );
    let stderr = refusal(|openapi, _| {
        openapi["components"]["schemas"]["Widget"]["properties"]["labels"] = serde_json::json!({
            "type": "array",
            "items": {"type": ["string", "null"]}
        });
    });
    assert!(
        stderr.contains("labels: nullable array items have no Rust shape"),
        "{stderr}"
    );
    let stderr = refusal(|openapi, _| {
        openapi["paths"]["/{accountId}/widgets.json"]["get"]["responses"]["201"] = serde_json::json!({"description": "also ok", "content": {"application/json": {"schema": {"$ref": "#/components/schemas/Widget"}}}});
    });
    assert!(
        stderr.contains("ListWidgets: its 2xx responses disagree on the body"),
        "{stderr}"
    );
    let stderr = refusal(|openapi, _| {
        let responses = &mut openapi["paths"]["/{accountId}/widgets.json"]["get"]["responses"];
        *responses = serde_json::json!({"404": {"description": "gone"}});
    });
    assert!(
        stderr.contains("\"ListWidgets\" has no 2xx response"),
        "{stderr}"
    );
}

#[test]
fn path_parameters_follow_the_template_and_must_all_be_bound() {
    let stderr = refusal(|openapi, _| {
        openapi["paths"]["/{accountId}/buckets/{bucketId}/widgets/{widgetId}"]["put"]["parameters"]
            .as_array_mut()
            .unwrap()
            .retain(|parameter| parameter["name"] != "widgetId");
    });
    assert!(
        stderr.contains("ReplaceWidget: /buckets/{bucketId}/widgets/{widgetId} names 2 placeholder(s) but 1 path parameter(s) are declared"),
        "{stderr}"
    );
    let stderr = refusal(|openapi, _| {
        openapi["paths"]["/{accountId}/buckets/{bucketId}/widgets/{widgetId}"]["put"]["parameters"]
            [2]["name"] = serde_json::json!("gadgetId");
    });
    assert!(
        stderr.contains("ReplaceWidget: path parameter gadgetId is not in /buckets/{bucketId}/widgets/{widgetId}"),
        "{stderr}"
    );

    // The declared order is not the argument order: the template's is.
    let root = std::env::temp_dir().join(format!(
        "basecamp-sdk-generator-order-{}",
        std::process::id()
    ));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(root.join("rust/generator")).unwrap();
    let mini = fixtures().join("mini");
    let mut openapi: serde_json::Value =
        serde_json::from_str(&fs::read_to_string(mini.join("openapi.json")).unwrap()).unwrap();
    let parameters = openapi["paths"]["/{accountId}/buckets/{bucketId}/widgets/{widgetId}"]["put"]
        ["parameters"]
        .as_array_mut()
        .unwrap();
    parameters.swap(1, 2);
    fs::write(
        root.join("openapi.json"),
        serde_json::to_string(&openapi).unwrap(),
    )
    .unwrap();
    fs::copy(
        mini.join("behavior-model.json"),
        root.join("behavior-model.json"),
    )
    .unwrap();
    fs::copy(
        mini.join("rust/generator/names.toml"),
        root.join("rust/generator/names.toml"),
    )
    .unwrap();
    let output = generate(&root, &root.join("out"));
    assert!(
        output.status.success(),
        "{}",
        String::from_utf8_lossy(&output.stderr)
    );
    let rendered = fs::read_to_string(root.join("out/services/widgets.rs")).unwrap();
    assert!(
        rendered.contains("pub async fn replace_widget(\n        &self,\n        bucket_id: i64,\n        widget_id: i64,"),
        "{rendered}"
    );
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn two_operations_sharing_an_envelope_must_agree_on_its_collection() {
    let stderr = refusal(|openapi, behavior| {
        let mut twin =
            openapi["paths"]["/{accountId}/widgets/{widgetId}/progress.json"]["get"].clone();
        twin["operationId"] = serde_json::json!("GetWidgetHistory");
        twin["x-basecamp-pagination"]["key"] = serde_json::json!("owner");
        openapi["components"]["schemas"]["GetWidgetProgressResponseContent"]["properties"]["owner"] =
            serde_json::json!({"type": "array", "items": {"$ref": "#/components/schemas/Owner"}});
        openapi["paths"]["/{accountId}/widgets/{widgetId}/history.json"] =
            serde_json::json!({"get": twin});
        behavior["operations"]["GetWidgetHistory"] =
            behavior["operations"]["GetWidgetProgress"].clone();
    });
    assert!(
        stderr.contains("paginates GetWidgetProgressResponseContent over `owner`, but another operation paginates it over `events`")
            || stderr.contains("paginates GetWidgetProgressResponseContent over `events`, but another operation paginates it over `owner`"),
        "{stderr}"
    );
}

#[test]
fn an_operation_without_a_tag_or_a_split_entry_fails_generation() {
    let stderr = refusal(|openapi, _| {
        openapi["paths"]["/{accountId}/widgets.json"]["get"]
            .as_object_mut()
            .unwrap()
            .remove("tags");
    });
    assert!(
        stderr.contains("ListWidgets has no tag and no [operation_services] entry in names.toml"),
        "{stderr}"
    );
}

#[test]
fn a_clearable_date_is_generated_as_a_date_change() {
    let types = acceptance(
        |openapi, _| {
            openapi["components"]["schemas"]["CreateWidgetRequestContent"]["properties"]["due_on"]
                ["x-basecamp-clearable"] = serde_json::json!({});
        },
        "types.rs",
    );
    assert!(
        types.contains(
            "    #[serde(default, skip_serializing_if = \"Option::is_none\")]\n    pub due_on: Option<DateChange>,"
        ),
        "a clearable date must be able to say leave, set and clear: {types}"
    );
}

#[test]
fn a_clearable_int64_is_generated_as_an_id_change() {
    let types = acceptance(
        |openapi, _| {
            openapi["components"]["schemas"]["CreateWidgetRequestContent"]["properties"]["owner_id"] = serde_json::json!({
                "type": "integer",
                "format": "int64",
                "x-basecamp-clearable": {}
            });
        },
        "types.rs",
    );
    assert!(
        types.contains(
            "    #[serde(default, skip_serializing_if = \"Option::is_none\")]\n    pub owner_id: Option<IdChange>,"
        ),
        "a clearable id must be able to say leave, set and clear: {types}"
    );
}

#[test]
fn a_clearable_member_that_is_neither_a_date_nor_an_int64_is_refused() {
    let stderr = refusal(|openapi, _| {
        openapi["components"]["schemas"]["CreateWidgetRequestContent"]["properties"]["color"]["x-basecamp-clearable"] =
            serde_json::json!({});
    });
    assert!(
        stderr.contains(
            "CreateWidgetRequestContent.color: x-basecamp-clearable has a Rust type only for a date or an int64"
        ),
        "{stderr}"
    );
}

#[test]
fn a_clearable_required_date_is_refused() {
    let stderr = refusal(|openapi, _| {
        let schema = &mut openapi["components"]["schemas"]["CreateWidgetRequestContent"];
        schema["properties"]["due_on"]["x-basecamp-clearable"] = serde_json::json!({});
        schema["required"] = serde_json::json!(["name", "due_on"]);
    });
    assert!(
        stderr.contains(
            "CreateWidgetRequestContent.due_on: x-basecamp-clearable on a required member"
        ),
        "{stderr}"
    );
}

// Every enum is open and has one Rust shape; what can still go wrong is the names. Two
// values that fold to one variant, or a value that becomes the `Unknown` catch-all, would
// otherwise fail to compile far from the cause or shadow the open case.
#[test]
fn enum_values_that_collide_as_variants_are_refused() {
    let stderr = refusal(|openapi, _| {
        openapi["components"]["schemas"]["Kind"]["enum"] =
            serde_json::json!(["Kanban::Card", "kanban_card"]);
    });
    assert!(
        stderr.contains(
            r#"Kind: enum values "Kanban::Card" and "kanban_card" both become KanbanCard"#
        ),
        "{stderr}"
    );
    let stderr = refusal(|openapi, _| {
        openapi["components"]["schemas"]["Kind"]["enum"] = serde_json::json!(["basic", "unknown"]);
    });
    assert!(
        stderr.contains(r#"Kind: enum value "unknown" becomes Unknown"#),
        "{stderr}"
    );
    let stderr = refusal(|openapi, _| {
        openapi["components"]["schemas"]["Kind"]["enum"] = serde_json::json!(["basic", "::"]);
    });
    assert!(
        stderr.contains(r#"Kind: enum value "::" has no Rust variant name"#),
        "{stderr}"
    );
}

// The format is what types a date (SPEC §10, Date/Time Fields), not Go's `x-go-type`:
// a hint that disagrees with the format loses, and a hint alone types nothing.
#[test]
fn the_format_types_a_date_and_x_go_type_does_not() {
    let types = acceptance(
        |openapi, _| {
            let widget = &mut openapi["components"]["schemas"]["Widget"]["properties"];
            widget["created_at"] = serde_json::json!({"type": "string", "format": "date"});
            widget["name"] = serde_json::json!({"type": "string", "x-go-type": "time.Time"});
        },
        "types.rs",
    );
    let widget = types
        .split("pub struct ")
        .find(|block| block.starts_with("Widget "))
        .expect("Widget is generated");
    assert!(widget.contains("pub created_at: Date,"), "{widget}");
    assert!(widget.contains("pub name: String,"), "{widget}");
}

// A date-or-instant bound is a `FlexibleTime` on a response and the caller's own string on
// a request (SPEC §10: "Request bounds are always the string the caller wrote").
#[test]
fn a_date_or_instant_bound_is_flexible_on_a_response_and_a_string_on_a_request() {
    let types = acceptance(
        |openapi, _| {
            openapi["components"]["schemas"]["CreateWidgetRequestContent"]["properties"]["starts_at"] =
                serde_json::json!({"type": "string", "x-basecamp-date-or-date-time": true});
        },
        "types.rs",
    );
    let request = types
        .split("pub struct ")
        .find(|block| block.starts_with("CreateWidgetRequestContent "))
        .expect("the request is generated");
    assert!(
        request.contains("pub starts_at: Option<String>,"),
        "{request}"
    );
    let widget = types
        .split("pub struct ")
        .find(|block| block.starts_with("Widget "))
        .expect("Widget is generated");
    assert!(
        widget.contains("pub starts_at: Option<FlexibleTime>,"),
        "{widget}"
    );
}

// The marker selects nothing: every enum is open (SPEC §10, Open Enums), so an enum the
// mapper somehow left unmarked still gets the `Unknown(String)` case, never a closed type.
#[test]
fn an_enum_without_the_open_marker_is_still_open() {
    let types = acceptance(
        |openapi, _| {
            openapi["components"]["schemas"]["Kind"]
                .as_object_mut()
                .unwrap()
                .remove("x-basecamp-open-enum");
        },
        "types.rs",
    );
    let kind = types
        .split("pub enum ")
        .find(|block| block.starts_with("Kind "))
        .expect("Kind is generated");
    assert!(kind.contains("Unknown(String),"), "{kind}");
}

/// The rule the shipped types are held to, read off the generated `types.rs` and the
/// `required` lists of `openapi.json` rather than the generator's own logic: a request struct
/// (no `#[non_exhaustive]`) with any required member, nullable or not, derives no `Default` and
/// has a `new` taking each one, one with no required member keeps `Default`, and every open enum defaults to its empty unknown value rather
/// than a declared one. A defaulted required member is sent as if the caller chose it: a
/// civil date as `1970-01-01`, an enum as its first value.
#[test]
fn shipped_request_structs_with_a_required_member_have_new_and_no_default() {
    let path = Path::new(env!("CARGO_MANIFEST_DIR")).join("../basecamp-sdk/src/generated/types.rs");
    let source = fs::read_to_string(path).unwrap();
    let lines: Vec<&str> = source.lines().collect();
    let openapi: serde_json::Value = serde_json::from_str(
        &fs::read_to_string(Path::new(env!("CARGO_MANIFEST_DIR")).join("../../openapi.json"))
            .unwrap(),
    )
    .unwrap();
    let (mut constructed, mut defaulted, mut enums) = (Vec::new(), Vec::new(), Vec::new());
    for (index, line) in lines.iter().enumerate() {
        if let Some(rest) = line.strip_prefix("pub enum ") {
            let name = rest.trim_end_matches(" {");
            let body: String = lines[index..]
                .iter()
                .take_while(|line| **line != "}")
                .copied()
                .collect::<Vec<_>>()
                .join("\n");
            assert!(
                !body.contains("#[default]"),
                "{name} defaults to a declared value"
            );
            assert!(
                source.contains(&format!(
                    "impl Default for {name} {{\n    /// The empty, unknown value (`\"\"`), not any value the API declares.\n    fn default() -> Self {{\n        Self::Unknown(String::new())\n    }}\n}}"
                )),
                "{name} does not default to Unknown(\"\")"
            );
            enums.push(name);
            continue;
        }
        let Some(rest) = line.strip_prefix("pub struct ") else {
            continue;
        };
        let name = rest.trim_end_matches(" {");
        if lines[index - 1] == "#[non_exhaustive]" {
            continue;
        }
        let derive = lines[index - 1];
        assert!(derive.starts_with("#[derive("), "{name}: {derive}");
        let required: Vec<&str> = openapi["components"]["schemas"][name]["required"]
            .as_array()
            .map(|list| list.iter().map(|wire| wire.as_str().unwrap()).collect())
            .unwrap_or_default();
        // A member that is not an `Option` is required on the wire: the check below cannot
        // pass by misreading a schema name, since such a struct has a required list.
        let declared_required = lines[index + 1..]
            .iter()
            .take_while(|line| **line != "}")
            .filter_map(|line| line.trim_start().strip_prefix("pub "))
            .any(|member| !member.split_once(": ").unwrap().1.starts_with("Option<"));
        assert!(
            !required.is_empty() || !declared_required,
            "{name}: a non-Option member but no required list in openapi.json"
        );
        check_new(&lines, index, name, &required);
        let required = required.len();
        let has_new = source.contains(&format!("impl {name} {{\n"))
            && lines
                .iter()
                .skip_while(|line| **line != format!("impl {name} {{"))
                .take_while(|line| **line != "}")
                .any(|line| line.trim_start().starts_with("pub fn new("));
        if required > 0 {
            assert!(
                !derive.contains("Default"),
                "{name} has a required member and derives Default"
            );
            assert!(has_new, "{name} has a required member and no `new`");
            constructed.push(name);
        } else {
            assert!(
                derive.contains("Default"),
                "{name} is all-optional and lost Default"
            );
            assert!(!has_new, "{name} is all-optional and has a `new`");
            defaulted.push(name);
        }
    }
    // Each kind is present, so none of the checks above passed for want of a case.
    assert!(
        constructed.len() > 50,
        "{} constructed request structs",
        constructed.len()
    );
    assert!(
        defaulted.len() > 20,
        "{} defaulted request structs",
        defaulted.len()
    );
    assert!(enums.len() >= 10, "{} enums", enums.len());
}

/// `name`'s `new` takes every member `required` names, and its doc says only what holds: a
/// `None` sentence only where some member is optional, an `Into<String>` one only where some
/// argument takes it.
fn check_new(lines: &[&str], index: usize, name: &str, required: &[&str]) {
    // `new`'s parameter list, whether rustfmt kept it on one line or broke it over several.
    let signature = lines
        .iter()
        .skip_while(|line| **line != format!("impl {name} {{"))
        .skip_while(|line| !line.trim_start().starts_with("pub fn new("))
        .scan(false, |done, line| {
            let emit = (!*done).then_some(*line);
            *done = line.contains(") -> Self");
            emit
        })
        .collect::<Vec<_>>()
        .join(" ");
    for wire in required {
        let ident = if *wire == "type" {
            "r#type".to_string()
        } else {
            (*wire).to_string()
        };
        assert!(
            signature.contains(&format!("{ident}: ")),
            "{name}::new does not take required member {wire}: {signature}"
        );
    }
    if !required.is_empty() {
        // The doc says only what holds: a `None` sentence only where some member is optional,
        // an `Into<String>` one only where some argument takes it.
        let doc: Vec<&str> = lines
            .iter()
            .skip_while(|line| **line != format!("impl {name} {{"))
            .skip(1)
            .take_while(|line| line.trim_start().starts_with("///"))
            .copied()
            .collect();
        let members = lines[index + 1..]
            .iter()
            .take_while(|line| **line != "}")
            .filter(|line| line.trim_start().starts_with("pub "))
            .count();
        assert_eq!(
            doc.iter()
                .any(|line| line.contains("Every optional member")),
            members > required.len(),
            "{name}: {doc:?}"
        );
        assert_eq!(
            doc.iter().any(|line| line.contains("Into<String>")),
            signature.contains("impl Into<String>"),
            "{name}: {doc:?}"
        );
    }
}

// SPEC §24: a link-action operation's `_by_link` sibling must never be emitted beside a
// method that already has its name.
#[test]
fn a_link_sibling_name_collision_fails_generation() {
    let stderr = refusal(|openapi, behavior| {
        openapi["paths"]["/{accountId}/widgets.json"]["post"]["operationId"] =
            serde_json::json!("ReplaceWidgetByLink");
        behavior["operations"]["ReplaceWidgetByLink"] =
            behavior["operations"]["CreateWidget"].clone();
    });
    assert!(
        stderr.contains("collides with ReplaceWidgetByLink"),
        "{stderr}"
    );
}

#[test]
fn a_link_sibling_is_emitted_beside_its_id_method() {
    let widgets = acceptance(|_, _| {}, "services/widgets.rs");
    assert!(
        widgets.contains("pub async fn trash_widget_by_link(&self, link: &WidgetLink)"),
        "{widgets}"
    );
    assert!(
        widgets.contains("link: &WidgetLink,\n        body: &CreateWidgetRequestContent,"),
        "the sibling takes the id method's body: {widgets}"
    );
}

#[test]
fn a_link_action_with_a_required_query_parameter_fails_generation() {
    let stderr = refusal(|openapi, _| {
        openapi["paths"]["/{accountId}/buckets/{bucketId}/widgets/{widgetId}"]["delete"]
            ["parameters"]
            .as_array_mut()
            .unwrap()
            .push(serde_json::json!({"name": "force", "in": "query", "required": true, "schema": {"type": "boolean"}}));
    });
    assert!(stderr.contains("the link owns its query"), "{stderr}");
}

#[test]
fn a_kind_whose_operations_disagree_on_the_suffix_fails_generation() {
    let stderr = refusal(|openapi, _| {
        openapi["paths"]["/{accountId}/buckets/{bucketId}/widgets/{widgetId}"]["delete"]["x-basecamp-link-action"]
            ["pathSuffix"] = serde_json::json!("gadgets/*");
    });
    assert!(stderr.contains("declares pathSuffix"), "{stderr}");
}

#[test]
fn a_link_member_whose_kind_has_no_operation_fails_generation() {
    let stderr = refusal(|openapi, _| {
        openapi["components"]["schemas"]["Widget"]["properties"]["self_url"]["x-basecamp-link"]["kind"] =
            serde_json::json!("Orphan");
    });
    assert!(
        stderr.contains("Widget.self_url is a Orphan link, but no operation"),
        "{stderr}"
    );
}

#[test]
fn a_link_on_a_member_that_is_not_a_string_fails_generation() {
    let stderr = refusal(|openapi, _| {
        openapi["components"]["schemas"]["Widget"]["properties"]["id"]["x-basecamp-link"] =
            serde_json::json!({"kind": "Widget"});
    });
    assert!(stderr.contains("not a plain string"), "{stderr}");
}

const REPLACE_WIDGET: &str = "/{accountId}/buckets/{bucketId}/widgets/{widgetId}";

/// The mini model's `ReplaceWidget` with its `explicitClears` and
/// `explicitClearDefaults` swapped for these.
fn with_explicit_clears(
    clears: serde_json::Value,
    defaults: serde_json::Value,
) -> impl FnOnce(&mut serde_json::Value, &mut serde_json::Value) {
    move |openapi, _| {
        let write = &mut openapi["paths"][REPLACE_WIDGET]["put"]["x-basecamp-write-semantics"];
        write["explicitClears"] = clears;
        write["explicitClearDefaults"] = defaults;
    }
}

// SPEC §18 "Explicit Clears": the golden output pins the fill as emitted, on the
// method and on its link sibling. These pin the refusals: a field the generator
// can't spell a clear for, or one the contract says is never filled, fails the
// generation by name rather than emitting a fill that sends the wrong thing.
#[test]
fn an_explicit_clear_that_is_not_a_request_member_fails_generation() {
    let stderr = refusal(with_explicit_clears(
        serde_json::json!(["due_on", "colour"]),
        serde_json::json!({}),
    ));
    assert!(
        stderr.contains("ReplaceWidget: explicit clear field \"colour\" is not a member"),
        "{stderr}"
    );
}

#[test]
fn an_explicit_clear_with_no_spellable_clear_fails_generation() {
    let stderr = refusal(with_explicit_clears(
        serde_json::json!(["owner"]),
        serde_json::json!({}),
    ));
    assert!(
        stderr.contains("ReplaceWidget: explicit clear field \"owner\" has type None"),
        "{stderr}"
    );
}

#[test]
fn an_explicit_clear_on_a_required_member_fails_generation() {
    let stderr = refusal(with_explicit_clears(
        serde_json::json!(["name"]),
        serde_json::json!({}),
    ));
    assert!(
        stderr.contains("explicit clear field \"name\" is required"),
        "{stderr}"
    );
}

// The method with explicit clears has a crate-private partial sibling, under the same
// route, that sends its generic body as it is: no fill, no default, no required member.
// The golden output pins the whole method; these pin what it must never become.
#[test]
fn an_operation_with_explicit_clears_has_a_crate_private_partial_sibling() {
    let rendered = acceptance(|_, _| {}, "services/widgets.rs");
    let start = rendered
        .find("async fn replace_widget_partial")
        .expect("a partial sibling");
    let sibling = &rendered[start..rendered[start..].find("\n    }\n").unwrap() + start];
    let head = &rendered[..start];
    assert!(
        head.ends_with("pub(crate) "),
        "crate-private, never public: {sibling}"
    );
    assert!(
        sibling.contains("<B: serde::Serialize + ?Sized>"),
        "{sibling}"
    );
    assert!(sibling.contains("body: &B"), "{sibling}");
    assert!(
        sibling.contains("operation(&routes::REPLACE_WIDGET,"),
        "the replace's own route: {sibling}"
    );
    assert!(sibling.contains("operation.json(body)?;"), "{sibling}");
    assert!(!sibling.contains("json_with_clears"), "{sibling}");
    // The public replace keeps its fill.
    let public = &rendered[rendered.find("pub async fn replace_widget(").unwrap()
        ..rendered
            .find("pub async fn replace_widget_by_link(")
            .unwrap()];
    assert!(public.contains("json_with_clears"), "{public}");
}

#[test]
fn an_explicit_clear_default_outside_the_clears_or_to_a_missing_source_fails_generation() {
    let stderr = refusal(with_explicit_clears(
        serde_json::json!(["starts_on"]),
        serde_json::json!({"due_on": "starts_on"}),
    ));
    assert!(
        stderr.contains("explicitClearDefaults names \"due_on\", which is not in explicitClears"),
        "{stderr}"
    );
    let stderr = refusal(with_explicit_clears(
        serde_json::json!(["due_on"]),
        serde_json::json!({"due_on": "begins_on"}),
    ));
    assert!(
        stderr.contains("explicit clear field \"begins_on\" is not a member"),
        "{stderr}"
    );
    let stderr = refusal(with_explicit_clears(
        serde_json::json!(["due_on"]),
        serde_json::json!({"due_on": "tag_ids"}),
    ));
    assert!(stderr.contains("a member of another type"), "{stderr}");
}

#[test]
fn an_operation_without_explicit_clears_sends_its_body_as_it_is() {
    let rendered = acceptance(
        with_explicit_clears(serde_json::Value::Null, serde_json::Value::Null),
        "services/widgets.rs",
    );
    assert!(!rendered.contains("json_with_clears"), "{rendered}");
    assert!(
        !rendered.contains("use crate::operation::Clear"),
        "{rendered}"
    );
    assert!(!rendered.contains("_partial"), "{rendered}");
}
