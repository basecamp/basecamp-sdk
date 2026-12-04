import BasecampMentions

// Everything here comes through `import BasecampMentions` alone.
func mentionsOnly(client: BasecampClient, person: Person) async throws -> String {
    let account: AccountClient = client.forAccount("1")
    _ = try await account.comments.expandMentions("hi", mentioning: [1])
    return try Mentions.markup(for: person)
}
