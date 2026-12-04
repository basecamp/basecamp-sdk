/*
 * Copyright 37signals LLC
 * SPDX-License-Identifier: Apache-2.0
 */
package com.basecamp.smithy;

import java.util.Optional;
import software.amazon.smithy.jsonschema.JsonSchemaMapper;
import software.amazon.smithy.jsonschema.JsonSchemaMapperContext;
import software.amazon.smithy.jsonschema.Schema;
import software.amazon.smithy.model.Model;
import software.amazon.smithy.model.node.Node;
import software.amazon.smithy.model.shapes.MemberShape;
import software.amazon.smithy.model.shapes.Shape;
import software.amazon.smithy.model.shapes.ShapeId;
import software.amazon.smithy.model.traits.DocumentationTrait;
import software.amazon.smithy.model.traits.Trait;

/**
 * Projects two things Smithy's OpenAPI converter cannot say on its own.
 *
 * <p><b>Wire formats.</b> A string shape carrying {@code @basecamp.traits#wireFormat}
 * gets {@code format: date} or {@code format: date-time}, or, for
 * {@code date-or-date-time}, no format and {@code x-basecamp-date-or-date-time: true}.
 * The trait is read off the member and then off its target, because a plain
 * string target is inlined into every member that names it.
 *
 * <p><b>Open enums.</b> Every Smithy {@code enum} is open — the IDL makes adding a
 * member a compatible change — and BC3 grows the sets these model. The schema
 * keeps its {@code enum} list, so a generator still gets the known values, and
 * gains {@code x-basecamp-open-enum: true}, which tells ours to decode a value
 * outside the list into an unknown case that keeps the raw string.
 */
public final class WireFormatSchemaMapper implements JsonSchemaMapper {

    static final ShapeId WIRE_FORMAT = ShapeId.from("basecamp.traits#wireFormat");
    static final String DATE_OR_DATE_TIME_EXTENSION = "x-basecamp-date-or-date-time";
    static final String OPEN_ENUM_EXTENSION = "x-basecamp-open-enum";

    @Override
    public Schema.Builder updateSchema(JsonSchemaMapperContext context, Schema.Builder builder) {
        Shape shape = context.getShape();
        Model model = context.getModel();
        Optional<String> format = wireFormat(shape);
        if (format.isEmpty() && shape.isMemberShape()) {
            format = shape.asMemberShape()
                    .flatMap(member -> model.getShape(member.getTarget()))
                    .flatMap(WireFormatSchemaMapper::wireFormat);
        }
        format.ifPresent(value -> apply(value, builder));

        // Keyed on the values, not the shape kind, so a string carrying the
        // legacy @enum trait is marked open too.
        if (builder.build().getEnumValues().filter(values -> !values.isEmpty()).isPresent()) {
            builder.putExtension(OPEN_ENUM_EXTENSION, Node.from(true));
        }

        // A member that targets an enum becomes a $ref, and the converter drops
        // the member's own documentation with it. OpenAPI 3.1 allows a
        // description beside $ref, so keep what the member says about this use
        // of the set (which values a request accepts, what a 422 means).
        // The converter writes such a member as a bare $ref without running
        // mappers on it, so the description goes on through its structure.
        if (shape.isStructureShape()) {
            Schema built = builder.build();
            for (MemberShape member : shape.members()) {
                Optional<String> doc = member.getTrait(DocumentationTrait.class).map(DocumentationTrait::getValue);
                boolean targetsEnum = model.getShape(member.getTarget()).map(Shape::isEnumShape).orElse(false);
                Schema property = built.getProperties().get(member.getMemberName());
                if (targetsEnum && doc.isPresent() && property != null && property.getRef().isPresent()
                        && property.getDescription().isEmpty()) {
                    builder.putProperty(member.getMemberName(), property.toBuilder().description(doc.get()).build());
                }
            }
        }
        return builder;
    }

    static void apply(String value, Schema.Builder builder) {
        switch (value) {
            case "date":
            case "date-time":
                builder.format(value);
                break;
            case "date-or-date-time":
                builder.format(null);
                builder.putExtension(DATE_OR_DATE_TIME_EXTENSION, Node.from(true));
                break;
            default:
                throw new IllegalArgumentException("unknown wireFormat " + value);
        }
    }

    private static Optional<String> wireFormat(Shape shape) {
        return shape.findTrait(WIRE_FORMAT).map(Trait::toNode).flatMap(node -> node.asStringNode())
                .map(node -> node.getValue());
    }
}
