use std::fmt::Write;

use crate::emit::{HEADER, string_literal};
use crate::model::{Model, link_type};

/// SPEC §24's link values: the `LinkKind` enum and one newtype per kind, each holding the URL
/// exactly as received and knowing the path suffix its operations declare.
pub(crate) fn render(model: &Model) -> String {
    let mut out = String::from(HEADER);
    out.push_str("//! The server-provided links of SPEC §24, one type per link kind. Re-exported, with the\n//! validation every link sibling runs, from [`crate::links`].\n\n");
    out.push_str("use serde::{Deserialize, Serialize};\n\n");
    out.push_str(
        "/// The kinds of server-provided link the model declares (SPEC §24 `LinkKind`).\n",
    );
    out.push_str(
        "#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, PartialOrd, Ord)]\n#[non_exhaustive]\n",
    );
    out.push_str("pub enum LinkKind {\n");
    for kind in model.link_kinds.keys() {
        writeln!(out, "    /// A [`{}`].\n    {kind},", link_type(kind)).unwrap();
    }
    out.push_str("}\n\n");
    out.push_str("impl LinkKind {\n    /// The kind as the model names it.\n    pub const fn as_str(self) -> &'static str {\n        match self {\n");
    for kind in model.link_kinds.keys() {
        writeln!(
            out,
            "            LinkKind::{kind} => {},",
            string_literal(kind)
        )
        .unwrap();
    }
    out.push_str("        }\n    }\n\n");
    out.push_str("    /// The path suffix a link of this kind must end with (SPEC §24 Link Validation step 5).\n    pub const fn path_suffix(self) -> &'static str {\n        match self {\n");
    for (kind, suffix) in &model.link_kinds {
        writeln!(
            out,
            "            LinkKind::{kind} => {},",
            string_literal(suffix)
        )
        .unwrap();
    }
    out.push_str("        }\n    }\n}\n\n");
    out.push_str("impl std::fmt::Display for LinkKind {\n    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {\n        f.write_str(self.as_str())\n    }\n}\n\n");

    for (kind, suffix) in &model.link_kinds {
        let name = link_type(kind);
        writeln!(
            out,
            "/// A `{kind}` link (SPEC §24): the URL Basecamp handed out, held exactly as received.\n///\n/// Build one from a model's accessor, or with [`{name}::new`] from a string you stored. The\n/// link siblings that take it check it before sending: absolute, on the client's API origin,\n/// in the client's account, ending in `{suffix}`.\n#[derive(Debug, Clone, PartialEq, Eq, Hash, PartialOrd, Ord, Serialize, Deserialize)]\n#[serde(transparent)]\npub struct {name}(String);\n"
        )
        .unwrap();
        writeln!(
            out,
            "impl {name} {{\n    /// A link from its URL, as received or as stored. Nothing is checked until it is sent.\n    pub fn new(url: impl Into<String>) -> {name} {{\n        {name}(url.into())\n    }}\n\n    /// The URL, exactly as received.\n    pub fn as_str(&self) -> &str {{\n        &self.0\n    }}\n\n    /// The URL, owned.\n    pub fn into_string(self) -> String {{\n        self.0\n    }}\n}}\n"
        )
        .unwrap();
        writeln!(
            out,
            "impl crate::links::Link for {name} {{\n    const KIND: LinkKind = LinkKind::{kind};\n\n    fn as_str(&self) -> &str {{\n        &self.0\n    }}\n}}\n"
        )
        .unwrap();
        writeln!(
            out,
            "impl From<String> for {name} {{\n    fn from(url: String) -> {name} {{\n        {name}(url)\n    }}\n}}\n\nimpl From<&str> for {name} {{\n    fn from(url: &str) -> {name} {{\n        {name}(url.to_string())\n    }}\n}}\n\nimpl From<{name}> for String {{\n    fn from(link: {name}) -> String {{\n        link.0\n    }}\n}}\n\nimpl AsRef<str> for {name} {{\n    fn as_ref(&self) -> &str {{\n        &self.0\n    }}\n}}\n\nimpl std::fmt::Display for {name} {{\n    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {{\n        f.write_str(&self.0)\n    }}\n}}\n"
        )
        .unwrap();
    }
    out
}
