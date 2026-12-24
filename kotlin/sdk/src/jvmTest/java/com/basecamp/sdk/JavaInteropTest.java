package com.basecamp.sdk;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.basecamp.sdk.generated.models.Project;
import com.basecamp.sdk.generated.models.ProjectPurpose;
import com.basecamp.sdk.generated.models.ProjectStatus;
import kotlinx.serialization.json.Json;
import org.junit.jupiter.api.Test;

/**
 * The published JVM artifact is called from Java too. This file compiles only
 * while a model's open-enum getter keeps its plain JVM name (getStatus, not
 * the getStatus-xxxx a value class would give it) and the known values are
 * static fields, so it is the guard against the enums going back to
 * @JvmInline value classes (SPEC.md §10, Open Enums).
 */
class JavaInteropTest {
    private static final String PROJECT = "{\"id\":1,\"status\":\"active\",\"purpose\":\"brand_new\","
        + "\"created_at\":\"2024-01-02T03:04:05Z\",\"updated_at\":\"2024-01-02T03:04:05Z\","
        + "\"name\":\"P\",\"url\":\"https://example.test/p.json\",\"app_url\":\"https://example.test/p\","
        + "\"people\":{\"team\":{\"count\":0,\"sample\":[]}}}";

    @Test
    void readsOpenEnumGettersAndConstantsFromJava() {
        Json json = Json.Default;
        Project project = json.decodeFromString(Project.Companion.serializer(), PROJECT);

        ProjectStatus status = project.getStatus();
        assertEquals(ProjectStatus.ACTIVE, status);
        assertTrue(status.isKnown());
        assertEquals("active", status.getValue());

        ProjectPurpose purpose = project.getPurpose();
        assertFalse(purpose.isKnown());
        assertEquals("brand_new", purpose.getValue());
    }

    @Test
    void buildsValuesFromJava() {
        assertSame(ProjectStatus.ARCHIVED, ProjectStatus.of("archived"));
        ProjectStatus unknown = ProjectStatus.of("brand_new");
        assertFalse(unknown.isKnown());
        assertEquals(unknown, ProjectStatus.of("brand_new"));
        assertTrue(ProjectStatus.entries.contains(ProjectStatus.TRASHED));
    }
}
