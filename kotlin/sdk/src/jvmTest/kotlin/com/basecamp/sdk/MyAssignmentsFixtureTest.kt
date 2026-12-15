package com.basecamp.sdk

import com.basecamp.sdk.generated.models.RecordingType
import com.basecamp.sdk.generated.myAssignments
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import kotlinx.coroutines.test.runTest
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals

/**
 * Cards and steps through the shared `spec/fixtures/my_assignments` bodies, as
 * bc3's shared assignable view sends them: the card table lists keep their
 * types, an on hold section keeps its own id with its column's URL, a step
 * rides in its card's or to-do's children, and a card listed only for its step
 * can have no assignees. JVM-only because `commonTest` has no filesystem;
 * `MyAssignmentsServiceTest` covers the paging.
 */
class MyAssignmentsFixtureTest {

    private fun repoRoot(): File {
        var dir: File? = File(".").absoluteFile
        while (dir != null && !File(dir, "openapi.json").isFile) dir = dir.parentFile
        return requireNotNull(dir) { "could not locate repo root from ${File(".").absolutePath}" }
    }

    private fun fixture(name: String): String = File(repoRoot(), "spec/fixtures/my_assignments/$name").readText()

    private fun client(body: String): BasecampClient = testBasecampClient {
        accessToken("test-token")
        engine = MockEngine {
            respond(
                content = body,
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
            )
        }
    }

    @Test
    fun byProjectListsDecodeCardsAndSteps() = runTest {
        val mineClient = client(fixture("by_project_cards.json"))
        val lists = mineClient.forAccount("195539477").myAssignments.listMyAssignmentsByProject()[0].lists
        assertEquals(
            listOf(
                RecordingType.KANBAN_TRIAGE, RecordingType.KANBAN_COLUMN, RecordingType.KANBAN_ON_HOLD,
                RecordingType.TODOSET, RecordingType.TODOLIST,
            ),
            lists.map { it.type },
        )

        val column = lists[1]
        val onHold = lists[2]
        assertNotEquals(column.id, onHold.id)
        assertEquals(column.appUrl, onHold.appUrl)
        assertEquals(onHold.id, onHold.assignments[0].parent?.id)

        val card = column.assignments[0]
        assertEquals("card", card.type)
        val step = card.children!!.single()
        assertEquals("step", step.type)
        assertEquals(card.id, step.parent?.id)
        assertEquals("2026-12-16", step.dueOn.toString())
        assertEquals(card.appUrl + "#__recording_1069480922", step.appUrl)

        val todo = lists[4].assignments[0]
        assertEquals(listOf("step"), todo.children?.map { it.type })
        assertNotEquals(todo.assignees?.first()?.id, todo.children?.first()?.assignees?.first()?.id)
        mineClient.close()

        val assignedClient = client(fixture("assignings_by_project_cards.json"))
        val assigned = assignedClient.forAccount("195539477").myAssignments.listMyAssigningsByProject()[0].lists
        assertEquals(listOf(RecordingType.KANBAN_NOT_NOW_COLUMN, RecordingType.KANBAN_COLUMN), assigned.map { it.type })
        val unassigned = assigned[1].assignments[0]
        assertEquals(0, unassigned.assignees?.size)
        assertEquals(listOf("step"), unassigned.children?.map { it.type })
        assignedClient.close()

        val overdueClient = client(fixture("overdue_assignings_steps.json"))
        val overdue = overdueClient.forAccount("195539477").myAssignments.listMyOverdueAssignings()
        assertEquals(listOf("step", "card"), overdue.map { it.type })
        assertEquals(1069480921L, overdue[0].parent?.id)
        assertEquals(0, overdue[0].children?.size)
        overdueClient.close()
    }
}
