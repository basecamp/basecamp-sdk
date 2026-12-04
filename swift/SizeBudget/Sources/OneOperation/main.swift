import BasecampBookmarks

let account = BasecampClient(accessToken: "t", userAgent: "size-budget").forAccount("1")
print(try await account.bookmarks.getBookmark(recordingId: 1).bookmarked)
