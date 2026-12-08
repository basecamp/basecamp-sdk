import BasecampURLResolution

// Everything here comes through `import BasecampURLResolution` alone.
func urlResolutionOnly(client: BasecampClient, link: String) throws -> Int? {
    let account: AccountClient = client.forAccount("1234567")
    switch try account.resolveURL(link, origins: ["https://app.example.com"]) {
    case .resource(let ref):
        if case .todo(let todoId) = ref.address { return todoId }
        return ref.id("todoId") ?? ref.bucketId ?? ref.anchor
    case .otherAccount, .unrecognized, .foreign, .invalid:
        return nil
    }
}
