import XCTest

@testable import Basecamp
@testable import BasecampSDKCore

/// Fields BC3 serves on chat lines, comments and Docs & Files items, read
/// through the generated services from the shared fixtures.
final class ServedReadsTests: XCTestCase {

    private func fixture(_ path: String) throws -> Data {
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try Data(contentsOf: repoRoot.appendingPathComponent("spec/fixtures/\(path)"))
    }

    private func account(serving data: Data) -> AccountClient {
        makeTestAccountClient(transport: MockTransport(statusCode: 200, data: data))
    }

    private func checkBoostsAndReplies(_ body: Data, title: String?, type: RecordingType?) async throws {
        let comments = Array(try await account(serving: body).comments.list(recordingId: 1))
        XCTAssertEqual(comments.count, 3)
        let (boosted, reply, orphan) = (comments[0], comments[1], comments[2])

        XCTAssertEqual(boosted.boosts?.count, 2)
        XCTAssertEqual(boosted.boosts?.first?.booster?.name, "Victor Cooper")
        XCTAssertNil(boosted.originalId)
        XCTAssertNil(boosted.excerpt)
        XCTAssertNil(boosted.original)

        XCTAssertEqual(reply.boosts?.count, 0)
        XCTAssertEqual(reply.originalId, boosted.id)
        XCTAssertEqual(reply.excerpt, "Super excited to get going!")
        let original = try XCTUnwrap(reply.original)
        XCTAssertEqual(original.id, boosted.id)
        XCTAssertEqual(original.status, .active)
        XCTAssertEqual(original.createdAt, boosted.createdAt)
        XCTAssertEqual(original.url, boosted.url)
        XCTAssertEqual(original.appUrl, boosted.appUrl)
        XCTAssertEqual(original.content, boosted.content)
        XCTAssertEqual(original.creator.name, boosted.creator.name)
        XCTAssertEqual(original.title, title)
        XCTAssertEqual(original.type, type)
        XCTAssertEqual(original.contentAttachments.count, 1)

        XCTAssertEqual(orphan.originalId, 1_069_479_370)
        XCTAssertEqual(orphan.excerpt, "Great job")
        XCTAssertNil(orphan.original)
    }

    func testCommentsListCarriesBoostsAndReplies() async throws {
        try await checkBoostsAndReplies(
            fixture("comments/replies_list.json"), title: "Re: We won Leto!", type: .comment)
    }

    /// `title` and `type` are optional, and BC3 sent neither before #15104.
    func testReadsAnOriginalWithoutTitleAndType() async throws {
        var comments = try XCTUnwrap(
            try JSONSerialization.jsonObject(with: fixture("comments/replies_list.json")) as? [[String: Any]])
        var original = try XCTUnwrap(comments[1]["original"] as? [String: Any])
        original["title"] = nil
        original["type"] = nil
        comments[1]["original"] = original
        try await checkBoostsAndReplies(
            JSONSerialization.data(withJSONObject: comments), title: nil, type: nil)
    }

    func testACommentWithoutBoostsOrAnOriginal() async throws {
        let comment = try await account(serving: fixture("comments/get.json")).comments.get(commentId: 1)
        XCTAssertNil(comment.boosts)
        XCTAssertNil(comment.originalId)
        XCTAssertNil(comment.excerpt)
        XCTAssertNil(comment.original)
    }

    func testChatLinesCarryUuidAndFileFields() async throws {
        let lines = Array(
            try await account(serving: fixture("campfires/gallery_lines.json")).campfires.listLines(campfireId: 1))
        XCTAssertEqual(lines.map(\.uuid), ["gallery-4f1c", nil, "reply-9b2e"])
        XCTAssertEqual(lines[0].title, "Leto hinges")

        let files = try XCTUnwrap(lines[0].attachments)
        XCTAssertEqual(files.map(\.byteSize), [204_800, 5_242_880, 512])
        XCTAssertEqual(files.map(\.width), [1024, nil, nil])
        XCTAssertEqual(files.map(\.height), [768, nil, nil])
        XCTAssertEqual(files.map(\.key), ["sample-key-hinge", "sample-key-demo", "sample-key-parts"])
        XCTAssertEqual(files.map(\.previewable), [true, true, false])
        XCTAssertEqual(files.map(\.processingPreview), [nil, true, nil])
        XCTAssertEqual(
            files[0].previewUrl, "https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/full")
        XCTAssertEqual(
            files[0].thumbnailUrl, "https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/card")
        XCTAssertEqual(lines[2].original?.attachments?.first?.key, "sample-key-hinge")
    }

    func testAChatLineWithoutUuidOrFileFields() async throws {
        let line = try await account(serving: fixture("campfires/upload_line_get.json"))
            .campfires.getLine(campfireId: 1, lineId: 2)
        XCTAssertNil(line.uuid)
        let file = try XCTUnwrap(line.attachments?.first)
        XCTAssertNil(file.width)
        XCTAssertNil(file.height)
        XCTAssertNil(file.key)
        XCTAssertNil(file.previewable)
        XCTAssertNil(file.processingPreview)
    }

    func testDocsAndFilesItemsCarryColor() async throws {
        let reads: [(String, String, (AccountClient) async throws -> String?)] = [
            ("vaults", "blue", { try await $0.vaults.get(vaultId: 1).color }),
            ("documents", "green", { try await $0.documents.get(documentId: 1).color }),
            ("uploads", "orange", { try await $0.uploads.get(uploadId: 1).color }),
            ("cloud_files", "aqua", { try await $0.cloudFiles.cloudFile(cloudFileId: 1).color }),
            ("google_documents", "purple", { try await $0.googleDocuments.googleDocument(googleDocumentId: 1).color }),
        ]
        for (name, color, read) in reads {
            var body = try XCTUnwrap(
                try JSONSerialization.jsonObject(with: fixture("\(name)/get.json")) as? [String: Any])
            let sent = try await read(account(serving: JSONSerialization.data(withJSONObject: body)))
            XCTAssertEqual(sent, color, name)
            body["color"] = NSNull()
            let null = try await read(account(serving: JSONSerialization.data(withJSONObject: body)))
            XCTAssertNil(null, name)
            body["color"] = nil
            let absent = try await read(account(serving: JSONSerialization.data(withJSONObject: body)))
            XCTAssertNil(absent, name)
        }
    }

    func testEverythingFilesCarryColor() async throws {
        let files = try await account(serving: fixture("everything/files.json")).everything.everythingFiles()
        XCTAssertEqual(files.map(\.color), ["orange", nil, nil])
    }

    func testAnAttachedFileCarriesItsPreviews() async throws {
        let files = Array(
            try await account(serving: fixture("everything/files.json")).everything.everythingFiles())
        XCTAssertNil(files[0].previewable)
        XCTAssertEqual([files[0].previewUrl, files[0].thumbnailUrl], [nil, nil])
        XCTAssertEqual(files[2].previewable, true)
        XCTAssertEqual(
            [files[2].previewUrl, files[2].thumbnailUrl],
            [
                "https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/full",
                "https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/card",
            ])
    }

    func testAFileInATodosNotesCarriesItsCaption() async throws {
        let todo = try await account(serving: fixture("todos/get.json")).todos.get(todoId: 1)
        XCTAssertEqual(todo.descriptionAttachments.map(\.caption), ["The locator board, front side", nil])
    }

    func testChatLinesCarrySoundPictureAndLanguage() async throws {
        let lines = Array(
            try await account(serving: fixture("campfires/play_and_code_lines.json"))
                .campfires.listLines(campfireId: 1))
        let (play, code) = (lines[0], lines[1])
        XCTAssertEqual(play.soundUrl, "https://3.basecamp.com/sounds/nyan.mp3")
        XCTAssertEqual(play.imageUrl, "https://3.basecamp.com/images/nyan.gif")
        XCTAssertNil(play.content)
        XCTAssertNil(play.language)
        let original = try XCTUnwrap(play.original)
        XCTAssertEqual([original.language, original.soundUrl, original.imageUrl], ["ruby", nil, nil])
        XCTAssertEqual([code.language, code.soundUrl, code.imageUrl], ["ruby", nil, nil])
        XCTAssertEqual(code.original?.soundUrl, "https://3.basecamp.com/sounds/trombone.mp3")
        XCTAssertEqual(code.original?.imageUrl, "https://3.basecamp.com/images/trombone.gif")
    }

    func testAPersonalAgentCarriesItsBoss() async throws {
        let agent = try await account(serving: fixture("people/get-personal-agent.json")).people.get(personId: 1)
        XCTAssertEqual(agent.boss?.id, 1_049_715_915)
        XCTAssertEqual(agent.boss?.name, "Victor Cooper")
    }

    func testAMessageFoundBySearchCarriesItsCategory() async throws {
        let results = Array(try await account(serving: fixture("search/results.json")).search.search(q: "leto"))
        XCTAssertEqual(results[0].category?.name, "Announcement")
        XCTAssertNil(results[1].category)
    }

    func testACardTableCarriesItsStreamName() async throws {
        let table = try await account(serving: fixture("cards/card_table.json")).cardTables.get(cardTableId: 1)
        XCTAssertEqual(table.signedStreamName, "InNhbXBsZS1jYXJkLXRhYmxlLXN0cmVhbSI=--sample-signature")
    }

    func testBacklinksCarryTheTextAroundTheLink() async throws {
        let backlinks = try await account(serving: fixture("recordings/backlinks.json"))
            .recordings.listBacklinks(recordingId: 1)
        let (todo, line) = (backlinks[0], backlinks[1])
        XCTAssertEqual(todo.type, .todo)
        XCTAssertEqual(todo.excerptHighlight, "Research findings")
        XCTAssertNotNil(todo.referencedAt)
        XCTAssertNil(todo.pingTitle)
        XCTAssertEqual([line.excerpt, line.excerptHighlight, line.pingTitle], [nil, nil, "Annie B."])
    }

    func testUnreadsNameWhatIsUnread() async throws {
        let unreads = try await account(serving: fixture("my_notifications/unreads.json")).myNotifications.myUnreads()
        XCTAssertEqual(unreads.map(\.section), ["inbox", "pings"])
    }
}
