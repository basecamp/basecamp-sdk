/*
 * Copyright 37signals LLC
 * SPDX-License-Identifier: Apache-2.0
 */
package com.basecamp.smithy;

import org.junit.jupiter.api.Test;
import software.amazon.smithy.model.node.Node;
import software.amazon.smithy.model.node.ObjectNode;

import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

class JsonExtensionPathMapperTest {

    private static ObjectNode paths(String... keys) {
        ObjectNode.Builder builder = ObjectNode.builder();
        for (String key : keys) {
            builder.withMember(key, ObjectNode.builder().withMember("get",
                    ObjectNode.builder().withMember("operationId", key).build()).build());
        }
        return builder.build();
    }

    @Test
    void addsTheExtensionToAPathEndingInALabel() {
        ObjectNode renamed = JsonExtensionPathMapper.rename(paths("/{accountId}/todos/{todoId}"));
        assertEquals(List.of("/{accountId}/todos/{todoId}.json"), List.copyOf(renamed.getStringMap().keySet()));
        // The path item moves whole: its operations come with it.
        assertEquals("/{accountId}/todos/{todoId}", renamed.expectObjectMember("/{accountId}/todos/{todoId}.json")
                .expectObjectMember("get").expectStringMember("operationId").getValue());
    }

    @Test
    void leavesAPathEndingInALiteralAlone() {
        ObjectNode renamed = JsonExtensionPathMapper.rename(paths(
                "/{accountId}/projects.json",
                "/{accountId}/projects/{projectId}/gauge.json",
                "/{accountId}/account/logo"));
        assertEquals(List.of("/{accountId}/projects.json", "/{accountId}/projects/{projectId}/gauge.json",
                "/{accountId}/account/logo"), List.copyOf(renamed.getStringMap().keySet()));
    }

    @Test
    void keepsThePathOrder() {
        ObjectNode renamed = JsonExtensionPathMapper.rename(paths(
                "/{accountId}/a.json", "/{accountId}/b/{id}", "/{accountId}/c.json"));
        assertEquals(List.of("/{accountId}/a.json", "/{accountId}/b/{id}.json", "/{accountId}/c.json"),
                List.copyOf(renamed.getStringMap().keySet()));
    }

    @Test
    void putsTheExtensionBeforeALiteralQuery() {
        ObjectNode renamed = JsonExtensionPathMapper.rename(paths(
                "/{accountId}/todolists/{todolistId}/groups/{groupId}?ungroup=true",
                "/{accountId}/projects.json?status=archived"));
        assertEquals(List.of("/{accountId}/todolists/{todolistId}/groups/{groupId}.json?ungroup=true",
                "/{accountId}/projects.json?status=archived"), List.copyOf(renamed.getStringMap().keySet()));
    }

    @Test
    void refusesToMergeIntoAQueryPathThatAlreadyCarriesTheExtension() {
        assertThrows(IllegalStateException.class, () -> JsonExtensionPathMapper.rename(paths(
                "/{accountId}/groups/{groupId}?ungroup=true", "/{accountId}/groups/{groupId}.json?ungroup=true")));
    }

    @Test
    void refusesToMergeIntoAPathThatAlreadyCarriesTheExtension() {
        IllegalStateException error = assertThrows(IllegalStateException.class, () ->
                JsonExtensionPathMapper.rename(paths("/{accountId}/todos/{todoId}", "/{accountId}/todos/{todoId}.json")));
        assertTrue(error.getMessage().contains("/{accountId}/todos/{todoId}"), error.getMessage());
    }

    @Test
    void leavesADocumentWithoutPathsAlone() {
        ObjectNode document = ObjectNode.builder().withMember("openapi", Node.from("3.1.0")).build();
        assertSame(document, new JsonExtensionPathMapper().updateNode(null, null, document));
    }
}
