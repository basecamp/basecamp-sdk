/*
 * Copyright 37signals LLC
 * SPDX-License-Identifier: Apache-2.0
 */
package com.basecamp.smithy;

import java.util.Map;
import software.amazon.smithy.model.node.Node;
import software.amazon.smithy.model.node.ObjectNode;
import software.amazon.smithy.model.traits.Trait;
import software.amazon.smithy.openapi.fromsmithy.Context;
import software.amazon.smithy.openapi.fromsmithy.OpenApiMapper;
import software.amazon.smithy.openapi.model.OpenApi;

/**
 * Gives every path that ends in a label the {@code .json} extension BC3
 * documents, so {@code /{accountId}/todos/{todoId}} projects as
 * {@code /{accountId}/todos/{todoId}.json}. A literal query in the URI stays
 * after the extension: {@code /groups/{groupId}?ungroup=true} projects as
 * {@code /groups/{groupId}.json?ungroup=true}.
 *
 * <p>Smithy cannot say this itself: an {@code @http} label must fill its whole
 * segment, so {@code uri: "/{accountId}/todos/{todoId}.json"} fails validation
 * ("Literal segments must not contain { or }"). A path ending in a literal
 * segment already carries the extension in the model ({@code /projects.json}).
 * Without it, BC3 still answers JSON, but only because the client sends
 * {@code Accept: application/json}, and the request URL differs from the
 * {@code url} BC3 itself renders for the same resource, so no HTTP cache
 * entry is shared between the two.
 *
 * <p>This replaces a pass in scripts/enhance-openapi-go-types.sh that did the
 * same for one path, {@code /{accountId}/reports/users/progress/{personId}}.
 *
 * <p>The rename is fail-closed: a path ending in a label whose suffixed form is
 * already a path in the document is refused, since merging two path items
 * could silently drop an operation.
 */
public final class JsonExtensionPathMapper implements OpenApiMapper {

    static final String EXTENSION = ".json";

    @Override
    public byte getOrder() {
        // Last: path keys are what other mappers and jsonAdd pointers name, so
        // the rename happens after everything that reads them by the model's
        // spelling.
        return 127;
    }

    @Override
    public ObjectNode updateNode(Context<? extends Trait> context, OpenApi openapi, ObjectNode node) {
        return node.getObjectMember("paths")
                .map(paths -> node.toBuilder().withMember("paths", rename(paths)).build())
                .orElse(node);
    }

    static ObjectNode rename(ObjectNode paths) {
        Map<String, Node> entries = paths.getStringMap();
        ObjectNode.Builder renamed = ObjectNode.builder();
        for (Map.Entry<String, Node> entry : entries.entrySet()) {
            String path = entry.getKey();
            String projected = project(path);
            if (!projected.equals(path) && entries.containsKey(projected)) {
                throw new IllegalStateException("Cannot add " + EXTENSION + " to " + path + ": "
                        + projected + " is already a path, and the two path items would merge");
            }
            renamed.withMember(projected, entry.getValue());
        }
        return renamed.build();
    }

    /**
     * The path with {@code .json} after its last label, when the path proper
     * (before any literal query Smithy carries in the URI, as in
     * {@code /groups/{groupId}?ungroup=true}) ends in one. BC3 spells that
     * case {@code /groups/3.json?ungroup=true}, so the extension goes before
     * the query.
     */
    static String project(String path) {
        int query = path.indexOf('?');
        String proper = query < 0 ? path : path.substring(0, query);
        String rest = query < 0 ? "" : path.substring(query);
        return endsInLabel(proper) ? proper + EXTENSION + rest : path;
    }

    static boolean endsInLabel(String path) {
        return path.endsWith("}");
    }
}
