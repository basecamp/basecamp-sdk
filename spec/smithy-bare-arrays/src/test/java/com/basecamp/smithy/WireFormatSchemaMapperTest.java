/*
 * Copyright 37signals LLC
 * SPDX-License-Identifier: Apache-2.0
 */
package com.basecamp.smithy;

import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import software.amazon.smithy.jsonschema.JsonSchemaConverter;
import software.amazon.smithy.jsonschema.Schema;
import software.amazon.smithy.jsonschema.SchemaDocument;
import software.amazon.smithy.model.Model;
import software.amazon.smithy.model.node.Node;
import software.amazon.smithy.model.shapes.ShapeId;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Converts a small model through Smithy's own JSON Schema converter with the
 * mapper installed, so the assertions see what the real build sees: inlined
 * string targets, enum members, and a member whose target carries no trait.
 */
class WireFormatSchemaMapperTest {

    private static final String MODEL = String.join("\n",
            "$version: \"2\"",
            "namespace basecamp.traits",
            "@trait(selector: \"string\")",
            "enum wireFormat {", "  DATE = \"date\"", "  DATE_TIME = \"date-time\"", "  DATE_OR_DATE_TIME = \"date-or-date-time\"", "}",
            "",
            "@wireFormat(\"date-time\") string Instant",
            "@wireFormat(\"date\") string Day",
            "@wireFormat(\"date-or-date-time\") string Either",
            "string Plain",
            "@enum([{value: \"x\"}, {value: \"y\"}])",
            "string LegacyEnum",
            "enum Status {", "  ACTIVE = \"active\"", "  KANBAN_CARD = \"Kanban::Card\"", "}",
            "",
            "structure Thing {",
            "  at: Instant",
            "  on: Day",
            "  bound: Either",
            "  name: Plain",
            "  legacy: LegacyEnum",
            "  status: Status",
            "  /// Which state this one is in.",
            "  documented: Status",
            "}");

    private static Schema thing;
    private static SchemaDocument document;

    @BeforeAll
    static void convert() {
        Model model = Model.assembler().addUnparsedModel("test.smithy", MODEL).assemble().unwrap();
        document = JsonSchemaConverter.builder()
                .model(model)
                .rootShape(ShapeId.from("basecamp.traits#Thing"))
                .addMapper(new WireFormatSchemaMapper())
                .build()
                .convert();
        thing = document.getRootSchema();
    }

    private static Schema property(String name) {
        return thing.getProperties().get(name);
    }

    @Test
    void dateTimeTargetCarriesDateTimeFormat() {
        assertEquals("date-time", property("at").getFormat().orElse(null));
        assertFalse(property("at").getExtension(WireFormatSchemaMapper.DATE_OR_DATE_TIME_EXTENSION).isPresent());
    }

    @Test
    void dateTargetCarriesDateFormat() {
        assertEquals("date", property("on").getFormat().orElse(null));
    }

    /** Neither format is true of a value that may be either, so neither is written. */
    @Test
    void dateOrDateTimeTargetCarriesNoFormatAndTheExtension() {
        assertFalse(property("bound").getFormat().isPresent());
        assertEquals(Node.from(true),
                property("bound").getExtension(WireFormatSchemaMapper.DATE_OR_DATE_TIME_EXTENSION).orElse(null));
    }

    @Test
    void plainStringIsUntouched() {
        assertFalse(property("name").getFormat().isPresent());
        assertFalse(property("name").getExtension(WireFormatSchemaMapper.OPEN_ENUM_EXTENSION).isPresent());
    }

    /**
     * The enum becomes its own definition; the member is a $ref to it, as in openapi.json.
     * The definition is anyOf [the known values, any string]: a bare enum is closed in
     * JSON Schema, and generators outside this repo refuse a value outside it.
     */
    @Test
    void enumIsWrittenOpenWithItsKnownValuesInTheFirstBranch() {
        String ref = property("status").getRef().orElseThrow();
        Schema status = document.getDefinition(ref).orElseThrow();
        assertTrue(status.getEnumValues().map(java.util.Collection::isEmpty).orElse(true), "a top-level enum would close the set");
        assertFalse(status.getType().isPresent(), () -> "type: " + status.toNode());
        java.util.List<Schema> branches = status.getAnyOf();
        assertEquals(2, branches.size());
        assertEquals("string", branches.get(0).getType().orElse(null));
        assertEquals(java.util.List.of("active", "Kanban::Card"), java.util.List.copyOf(branches.get(0).getEnumValues().orElseThrow()));
        assertEquals("string", branches.get(1).getType().orElse(null));
        assertTrue(branches.get(1).getEnumValues().map(java.util.Collection::isEmpty).orElse(true));
        assertEquals(Node.from(true), status.getExtension(WireFormatSchemaMapper.OPEN_ENUM_EXTENSION).orElse(null));
    }

    @Test
    void legacyEnumTraitIsMarkedOpenToo() {
        Schema legacy = property("legacy");
        Schema resolved = legacy.getRef().flatMap(document::getDefinition).orElse(legacy);
        assertEquals(Node.from(true), resolved.getExtension(WireFormatSchemaMapper.OPEN_ENUM_EXTENSION).orElse(null));
    }

    /** A documented member keeps its description beside the $ref; an undocumented one gets none. */
    @Test
    void enumMemberKeepsItsDocumentationBesideTheRef() {
        assertTrue(property("documented").getRef().isPresent());
        assertEquals("Which state this one is in.", property("documented").getDescription().orElse(null));
        assertFalse(property("status").getDescription().isPresent());
    }
}
