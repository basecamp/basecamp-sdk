import BasecampRecordingSummaries

// Everything here comes through `import BasecampRecordingSummaries` alone.
func recordingSummariesOnly(client: BasecampClient) async throws -> Person? {
    let account: AccountClient = client.forAccount("1")
    let summary = try await account.recordings.summarize(
        RecordingRef(bucketId: 1, recordingId: 2, eventType: "chat.line.created"))
    return summary.creator
}
