// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCampfireLineOriginal
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedTodoBucket

public struct CreateUploadCampfireOptions: Sendable {
    /// A unique string the caller generates for this upload, up to 255 characters, as on CreateCampfireLine: the line carries it back, and repeating the upload with it within a day answers with the line the first attempt created.
    public var uuid: String?

    public init(uuid: String? = nil) {
        self.uuid = uuid
    }
}

public struct ListLinesCampfireOptions: Sendable {
    /// created_at|updated_at
    public var sort: String?
    /// asc|desc
    public var direction: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        sort: String? = nil,
        direction: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.sort = sort
        self.direction = direction
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListLinesPageCampfireOptions: Sendable {
    /// created_at|updated_at
    public var sort: String?
    /// asc|desc
    public var direction: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(sort: String? = nil, direction: String? = nil, page: Int? = nil) {
        self.sort = sort
        self.direction = direction
        self.page = page
    }
}

public struct ListUploadsCampfireOptions: Sendable {
    /// created_at|updated_at
    public var sort: String?
    /// asc|desc
    public var direction: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        sort: String? = nil,
        direction: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.sort = sort
        self.direction = direction
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListUploadsPageCampfireOptions: Sendable {
    /// created_at|updated_at
    public var sort: String?
    /// asc|desc
    public var direction: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(sort: String? = nil, direction: String? = nil, page: Int? = nil) {
        self.sort = sort
        self.direction = direction
        self.page = page
    }
}

public struct ListCampfireOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPageCampfireOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}

public struct ListChatbotsCampfireOptions: Sendable {
    public var maxItems: Int?

    public init(maxItems: Int? = nil) {
        self.maxItems = maxItems
    }
}


/// The `CampfiresService` surface as a protocol, for injecting a test double.
///
/// Depend on `any CampfiresServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.campfires` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol CampfiresServiceProtocol: Sendable {
    func createLine(campfireId: Int, req: CreateCampfireLineRequest, requestOptions: RequestOptions) async throws -> CampfireLine?
    func createUpload(campfireId: Int, data: Data, contentType: String, name: String, options: CreateUploadCampfireOptions?, requestOptions: RequestOptions) async throws -> CampfireLine
    func createUpload(campfireId: Int, body: RequestBody, name: String, options: CreateUploadCampfireOptions?, requestOptions: RequestOptions) async throws -> CampfireLine
    func createChatbot(bucketId: Int, campfireId: Int, req: CreateChatbotRequest, requestOptions: RequestOptions) async throws -> Chatbot
    func deleteLine(campfireId: Int, lineId: Int, requestOptions: RequestOptions) async throws
    func deleteChatbot(bucketId: Int, campfireId: Int, chatbotId: Int, requestOptions: RequestOptions) async throws
    func get(campfireId: Int, requestOptions: RequestOptions) async throws -> Campfire
    func getLine(campfireId: Int, lineId: Int, requestOptions: RequestOptions) async throws -> CampfireLine
    func getChatbot(bucketId: Int, campfireId: Int, chatbotId: Int, requestOptions: RequestOptions) async throws -> Chatbot
    func listLines(campfireId: Int, options: ListLinesCampfireOptions?, requestOptions: RequestOptions) async throws -> ListResult<CampfireLine>
    func listLinesPage(campfireId: Int, options: ListLinesPageCampfireOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<CampfireLine>
    func listUploads(campfireId: Int, options: ListUploadsCampfireOptions?, requestOptions: RequestOptions) async throws -> ListResult<CampfireLine>
    func listUploadsPage(campfireId: Int, options: ListUploadsPageCampfireOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<CampfireLine>
    func list(options: ListCampfireOptions?, requestOptions: RequestOptions) async throws -> ListResult<Campfire>
    func listPage(options: ListPageCampfireOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Campfire>
    func listChatbots(bucketId: Int, campfireId: Int, options: ListChatbotsCampfireOptions?, requestOptions: RequestOptions) async throws -> ListResult<Chatbot>
    func listChatbotsPage(bucketId: Int, campfireId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Chatbot>
    func updateLine(campfireId: Int, lineId: Int, req: UpdateCampfireLineRequest, requestOptions: RequestOptions) async throws -> CampfireLine
    func updateChatbot(bucketId: Int, campfireId: Int, chatbotId: Int, req: UpdateChatbotRequest, requestOptions: RequestOptions) async throws -> Chatbot
}

extension CampfiresServiceProtocol {
    @_alwaysEmitIntoClient public func createLine(campfireId: Int, req: CreateCampfireLineRequest) async throws -> CampfireLine? {
        return try await createLine(campfireId: campfireId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func createUpload(campfireId: Int, data: Data, contentType: String, name: String) async throws -> CampfireLine {
        return try await createUpload(campfireId: campfireId, data: data, contentType: contentType, name: name, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func createUpload(campfireId: Int, data: Data, contentType: String, name: String, options: CreateUploadCampfireOptions?) async throws -> CampfireLine {
        return try await createUpload(campfireId: campfireId, data: data, contentType: contentType, name: name, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func createUpload(campfireId: Int, data: Data, contentType: String, name: String, requestOptions: RequestOptions) async throws -> CampfireLine {
        return try await createUpload(campfireId: campfireId, data: data, contentType: contentType, name: name, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func createUpload(campfireId: Int, body: RequestBody, name: String) async throws -> CampfireLine {
        return try await createUpload(campfireId: campfireId, body: body, name: name, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func createUpload(campfireId: Int, body: RequestBody, name: String, options: CreateUploadCampfireOptions?) async throws -> CampfireLine {
        return try await createUpload(campfireId: campfireId, body: body, name: name, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func createUpload(campfireId: Int, body: RequestBody, name: String, requestOptions: RequestOptions) async throws -> CampfireLine {
        return try await createUpload(campfireId: campfireId, body: body, name: name, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func createChatbot(bucketId: Int, campfireId: Int, req: CreateChatbotRequest) async throws -> Chatbot {
        return try await createChatbot(bucketId: bucketId, campfireId: campfireId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func deleteLine(campfireId: Int, lineId: Int) async throws {
        try await deleteLine(campfireId: campfireId, lineId: lineId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func deleteChatbot(bucketId: Int, campfireId: Int, chatbotId: Int) async throws {
        try await deleteChatbot(bucketId: bucketId, campfireId: campfireId, chatbotId: chatbotId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func get(campfireId: Int) async throws -> Campfire {
        return try await get(campfireId: campfireId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func getLine(campfireId: Int, lineId: Int) async throws -> CampfireLine {
        return try await getLine(campfireId: campfireId, lineId: lineId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func getChatbot(bucketId: Int, campfireId: Int, chatbotId: Int) async throws -> Chatbot {
        return try await getChatbot(bucketId: bucketId, campfireId: campfireId, chatbotId: chatbotId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listLines(campfireId: Int) async throws -> ListResult<CampfireLine> {
        return try await listLines(campfireId: campfireId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listLines(campfireId: Int, options: ListLinesCampfireOptions?) async throws -> ListResult<CampfireLine> {
        return try await listLines(campfireId: campfireId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listLines(campfireId: Int, requestOptions: RequestOptions) async throws -> ListResult<CampfireLine> {
        return try await listLines(campfireId: campfireId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listLinesPage(campfireId: Int) async throws -> Page<CampfireLine> {
        return try await listLinesPage(campfireId: campfireId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listLinesPage(campfireId: Int, options: ListLinesPageCampfireOptions?) async throws -> Page<CampfireLine> {
        return try await listLinesPage(campfireId: campfireId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listLinesPage(campfireId: Int, continuation: String?) async throws -> Page<CampfireLine> {
        return try await listLinesPage(campfireId: campfireId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listLinesPage(campfireId: Int, options: ListLinesPageCampfireOptions?, continuation: String?) async throws -> Page<CampfireLine> {
        return try await listLinesPage(campfireId: campfireId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listLinesPage(campfireId: Int, requestOptions: RequestOptions) async throws -> Page<CampfireLine> {
        return try await listLinesPage(campfireId: campfireId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listLinesPage(campfireId: Int, options: ListLinesPageCampfireOptions?, requestOptions: RequestOptions) async throws -> Page<CampfireLine> {
        return try await listLinesPage(campfireId: campfireId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listLinesPage(campfireId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<CampfireLine> {
        return try await listLinesPage(campfireId: campfireId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listUploads(campfireId: Int) async throws -> ListResult<CampfireLine> {
        return try await listUploads(campfireId: campfireId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listUploads(campfireId: Int, options: ListUploadsCampfireOptions?) async throws -> ListResult<CampfireLine> {
        return try await listUploads(campfireId: campfireId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listUploads(campfireId: Int, requestOptions: RequestOptions) async throws -> ListResult<CampfireLine> {
        return try await listUploads(campfireId: campfireId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listUploadsPage(campfireId: Int) async throws -> Page<CampfireLine> {
        return try await listUploadsPage(campfireId: campfireId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listUploadsPage(campfireId: Int, options: ListUploadsPageCampfireOptions?) async throws -> Page<CampfireLine> {
        return try await listUploadsPage(campfireId: campfireId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listUploadsPage(campfireId: Int, continuation: String?) async throws -> Page<CampfireLine> {
        return try await listUploadsPage(campfireId: campfireId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listUploadsPage(campfireId: Int, options: ListUploadsPageCampfireOptions?, continuation: String?) async throws -> Page<CampfireLine> {
        return try await listUploadsPage(campfireId: campfireId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listUploadsPage(campfireId: Int, requestOptions: RequestOptions) async throws -> Page<CampfireLine> {
        return try await listUploadsPage(campfireId: campfireId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listUploadsPage(campfireId: Int, options: ListUploadsPageCampfireOptions?, requestOptions: RequestOptions) async throws -> Page<CampfireLine> {
        return try await listUploadsPage(campfireId: campfireId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listUploadsPage(campfireId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<CampfireLine> {
        return try await listUploadsPage(campfireId: campfireId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func list() async throws -> ListResult<Campfire> {
        return try await list(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(options: ListCampfireOptions?) async throws -> ListResult<Campfire> {
        return try await list(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func list(requestOptions: RequestOptions) async throws -> ListResult<Campfire> {
        return try await list(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage() async throws -> Page<Campfire> {
        return try await listPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPageCampfireOptions?) async throws -> Page<Campfire> {
        return try await listPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(continuation: String?) async throws -> Page<Campfire> {
        return try await listPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPageCampfireOptions?, continuation: String?) async throws -> Page<Campfire> {
        return try await listPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listPage(requestOptions: RequestOptions) async throws -> Page<Campfire> {
        return try await listPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPageCampfireOptions?, requestOptions: RequestOptions) async throws -> Page<Campfire> {
        return try await listPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<Campfire> {
        return try await listPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listChatbots(bucketId: Int, campfireId: Int) async throws -> ListResult<Chatbot> {
        return try await listChatbots(bucketId: bucketId, campfireId: campfireId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listChatbots(bucketId: Int, campfireId: Int, options: ListChatbotsCampfireOptions?) async throws -> ListResult<Chatbot> {
        return try await listChatbots(bucketId: bucketId, campfireId: campfireId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listChatbots(bucketId: Int, campfireId: Int, requestOptions: RequestOptions) async throws -> ListResult<Chatbot> {
        return try await listChatbots(bucketId: bucketId, campfireId: campfireId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listChatbotsPage(bucketId: Int, campfireId: Int) async throws -> Page<Chatbot> {
        return try await listChatbotsPage(bucketId: bucketId, campfireId: campfireId, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listChatbotsPage(bucketId: Int, campfireId: Int, continuation: String?) async throws -> Page<Chatbot> {
        return try await listChatbotsPage(bucketId: bucketId, campfireId: campfireId, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listChatbotsPage(bucketId: Int, campfireId: Int, requestOptions: RequestOptions) async throws -> Page<Chatbot> {
        return try await listChatbotsPage(bucketId: bucketId, campfireId: campfireId, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func updateLine(campfireId: Int, lineId: Int, req: UpdateCampfireLineRequest) async throws -> CampfireLine {
        return try await updateLine(campfireId: campfireId, lineId: lineId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateChatbot(bucketId: Int, campfireId: Int, chatbotId: Int, req: UpdateChatbotRequest) async throws -> Chatbot {
        return try await updateChatbot(bucketId: bucketId, campfireId: campfireId, chatbotId: chatbotId, req: req, requestOptions: .init())
    }
}

extension CampfiresServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func createLine(campfireId: Int, req: CreateCampfireLineRequest, requestOptions: RequestOptions) async throws -> CampfireLine? {
        throw NotFakedError(service: "CampfiresService", method: "createLine", requirement: "createLine(campfireId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func createUpload(campfireId: Int, data: Data, contentType: String, name: String, options: CreateUploadCampfireOptions?, requestOptions: RequestOptions) async throws -> CampfireLine {
        throw NotFakedError(service: "CampfiresService", method: "createUpload", requirement: "createUpload(campfireId:data:contentType:name:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func createUpload(campfireId: Int, body: RequestBody, name: String, options: CreateUploadCampfireOptions?, requestOptions: RequestOptions) async throws -> CampfireLine {
        throw NotFakedError(service: "CampfiresService", method: "createUpload", requirement: "createUpload(campfireId:body:name:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func createChatbot(bucketId: Int, campfireId: Int, req: CreateChatbotRequest, requestOptions: RequestOptions) async throws -> Chatbot {
        throw NotFakedError(service: "CampfiresService", method: "createChatbot", requirement: "createChatbot(bucketId:campfireId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func deleteLine(campfireId: Int, lineId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "CampfiresService", method: "deleteLine", requirement: "deleteLine(campfireId:lineId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func deleteChatbot(bucketId: Int, campfireId: Int, chatbotId: Int, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "CampfiresService", method: "deleteChatbot", requirement: "deleteChatbot(bucketId:campfireId:chatbotId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func get(campfireId: Int, requestOptions: RequestOptions) async throws -> Campfire {
        throw NotFakedError(service: "CampfiresService", method: "get", requirement: "get(campfireId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getLine(campfireId: Int, lineId: Int, requestOptions: RequestOptions) async throws -> CampfireLine {
        throw NotFakedError(service: "CampfiresService", method: "getLine", requirement: "getLine(campfireId:lineId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getChatbot(bucketId: Int, campfireId: Int, chatbotId: Int, requestOptions: RequestOptions) async throws -> Chatbot {
        throw NotFakedError(service: "CampfiresService", method: "getChatbot", requirement: "getChatbot(bucketId:campfireId:chatbotId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listLines(campfireId: Int, options: ListLinesCampfireOptions?, requestOptions: RequestOptions) async throws -> ListResult<CampfireLine> {
        throw NotFakedError(service: "CampfiresService", method: "listLines", requirement: "listLines(campfireId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listLinesPage(campfireId: Int, options: ListLinesPageCampfireOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<CampfireLine> {
        throw NotFakedError(service: "CampfiresService", method: "listLinesPage", requirement: "listLinesPage(campfireId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listUploads(campfireId: Int, options: ListUploadsCampfireOptions?, requestOptions: RequestOptions) async throws -> ListResult<CampfireLine> {
        throw NotFakedError(service: "CampfiresService", method: "listUploads", requirement: "listUploads(campfireId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listUploadsPage(campfireId: Int, options: ListUploadsPageCampfireOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<CampfireLine> {
        throw NotFakedError(service: "CampfiresService", method: "listUploadsPage", requirement: "listUploadsPage(campfireId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func list(options: ListCampfireOptions?, requestOptions: RequestOptions) async throws -> ListResult<Campfire> {
        throw NotFakedError(service: "CampfiresService", method: "list", requirement: "list(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listPage(options: ListPageCampfireOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Campfire> {
        throw NotFakedError(service: "CampfiresService", method: "listPage", requirement: "listPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listChatbots(bucketId: Int, campfireId: Int, options: ListChatbotsCampfireOptions?, requestOptions: RequestOptions) async throws -> ListResult<Chatbot> {
        throw NotFakedError(service: "CampfiresService", method: "listChatbots", requirement: "listChatbots(bucketId:campfireId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listChatbotsPage(bucketId: Int, campfireId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Chatbot> {
        throw NotFakedError(service: "CampfiresService", method: "listChatbotsPage", requirement: "listChatbotsPage(bucketId:campfireId:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateLine(campfireId: Int, lineId: Int, req: UpdateCampfireLineRequest, requestOptions: RequestOptions) async throws -> CampfireLine {
        throw NotFakedError(service: "CampfiresService", method: "updateLine", requirement: "updateLine(campfireId:lineId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateChatbot(bucketId: Int, campfireId: Int, chatbotId: Int, req: UpdateChatbotRequest, requestOptions: RequestOptions) async throws -> Chatbot {
        throw NotFakedError(service: "CampfiresService", method: "updateChatbot", requirement: "updateChatbot(bucketId:campfireId:chatbotId:req:requestOptions:)")
    }
}

public final class CampfiresService: BaseService, @unchecked Sendable {
    /// Create a new line (message) in a campfire
    public func createLine(campfireId: Int, req: CreateCampfireLineRequest, requestOptions: RequestOptions = .init()) async throws -> CampfireLine? {
        return try await requestIfAny(
            OperationInfo(service: "Campfires", operation: "CreateCampfireLine", resourceType: "campfire_line", isMutation: true, resourceId: campfireId),
            method: "POST",
            path: "/chats/\(campfireId)/lines.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateCampfireLine"),
            requestOptions: requestOptions
        )
    }

    /// Upload a file to a campfire
    public func createUpload(campfireId: Int, data: Data, contentType: String, name: String, options: CreateUploadCampfireOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> CampfireLine {
        var queryItems: [URLQueryItem] = []
        queryItems.append(URLQueryItem(name: "name", value: name))
        if let uuid = options?.uuid {
            queryItems.append(URLQueryItem(name: "uuid", value: uuid))
        }
        return try await request(
            OperationInfo(service: "Campfires", operation: "CreateCampfireUpload", resourceType: "campfire_upload", isMutation: true, resourceId: campfireId),
            method: "POST",
            path: "/chats/\(campfireId)/uploads.json" + queryString(queryItems),
            body: data,
            contentType: contentType,
            retryConfig: Metadata.retryConfig(for: "CreateCampfireUpload"),
            requestOptions: requestOptions
        )
    }

    /// Upload a file to a campfire
    /// Streams the upload from `body` (a file or a stream, opened once per attempt) and reports its progress.
    public func createUpload(campfireId: Int, body: RequestBody, name: String, options: CreateUploadCampfireOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> CampfireLine {
        var queryItems: [URLQueryItem] = []
        queryItems.append(URLQueryItem(name: "name", value: name))
        if let uuid = options?.uuid {
            queryItems.append(URLQueryItem(name: "uuid", value: uuid))
        }
        return try await request(
            OperationInfo(service: "Campfires", operation: "CreateCampfireUpload", resourceType: "campfire_upload", isMutation: true, resourceId: campfireId),
            method: "POST",
            path: "/chats/\(campfireId)/uploads.json" + queryString(queryItems),
            requestBody: body,
            retryConfig: Metadata.retryConfig(for: "CreateCampfireUpload"),
            requestOptions: requestOptions
        )
    }

    /// Builds this request without sending it, for a transfer service to send (SPEC §13 "Prepared Requests").
    /// Builds this request without sending it, for a transfer service to send (SPEC §13 "Prepared Requests").
    public func prepareCreateUpload(campfireId: Int, body: RequestBody, name: String, options: CreateUploadCampfireOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> PreparedRequest<CampfireLine> {
        var queryItems: [URLQueryItem] = []
        queryItems.append(URLQueryItem(name: "name", value: name))
        if let uuid = options?.uuid {
            queryItems.append(URLQueryItem(name: "uuid", value: uuid))
        }
        return try await prepare(
            OperationInfo(service: "Campfires", operation: "CreateCampfireUpload", resourceType: "campfire_upload", isMutation: true, resourceId: campfireId),
            method: "POST",
            path: "/chats/\(campfireId)/uploads.json" + queryString(queryItems),
            requestBody: body,
            requestOptions: requestOptions
        )
    }

    /// Create a new chatbot for a campfire
    public func createChatbot(bucketId: Int, campfireId: Int, req: CreateChatbotRequest, requestOptions: RequestOptions = .init()) async throws -> Chatbot {
        return try await request(
            OperationInfo(service: "Campfires", operation: "CreateChatbot", resourceType: "chatbot", isMutation: true, projectId: bucketId, resourceId: campfireId),
            method: "POST",
            path: "/buckets/\(bucketId)/chats/\(campfireId)/integrations.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateChatbot"),
            requestOptions: requestOptions
        )
    }

    /// Delete a campfire line; allowed for the line's creator or an admin.
    public func deleteLine(campfireId: Int, lineId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Campfires", operation: "DeleteCampfireLine", resourceType: "campfire_line", isMutation: true, resourceId: lineId),
            method: "DELETE",
            path: "/chats/\(campfireId)/lines/\(lineId).json",
            retryConfig: Metadata.retryConfig(for: "DeleteCampfireLine"),
            requestOptions: requestOptions
        )
    }

    /// Delete a chatbot
    public func deleteChatbot(bucketId: Int, campfireId: Int, chatbotId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Campfires", operation: "DeleteChatbot", resourceType: "chatbot", isMutation: true, projectId: bucketId, resourceId: chatbotId),
            method: "DELETE",
            path: "/buckets/\(bucketId)/chats/\(campfireId)/integrations/\(chatbotId).json",
            retryConfig: Metadata.retryConfig(for: "DeleteChatbot"),
            requestOptions: requestOptions
        )
    }

    /// Get a campfire by ID
    public func get(campfireId: Int, requestOptions: RequestOptions = .init()) async throws -> Campfire {
        return try await request(
            OperationInfo(service: "Campfires", operation: "GetCampfire", resourceType: "campfire", isMutation: false, resourceId: campfireId),
            method: "GET",
            path: "/chats/\(campfireId).json",
            retryConfig: Metadata.retryConfig(for: "GetCampfire"),
            requestOptions: requestOptions
        )
    }

    /// Get a campfire line by ID
    public func getLine(campfireId: Int, lineId: Int, requestOptions: RequestOptions = .init()) async throws -> CampfireLine {
        return try await request(
            OperationInfo(service: "Campfires", operation: "GetCampfireLine", resourceType: "campfire_line", isMutation: false, resourceId: lineId),
            method: "GET",
            path: "/chats/\(campfireId)/lines/\(lineId).json",
            retryConfig: Metadata.retryConfig(for: "GetCampfireLine"),
            requestOptions: requestOptions
        )
    }

    /// Get a chatbot by ID
    public func getChatbot(bucketId: Int, campfireId: Int, chatbotId: Int, requestOptions: RequestOptions = .init()) async throws -> Chatbot {
        return try await request(
            OperationInfo(service: "Campfires", operation: "GetChatbot", resourceType: "chatbot", isMutation: false, projectId: bucketId, resourceId: chatbotId),
            method: "GET",
            path: "/buckets/\(bucketId)/chats/\(campfireId)/integrations/\(chatbotId).json",
            retryConfig: Metadata.retryConfig(for: "GetChatbot"),
            requestOptions: requestOptions
        )
    }

    /// List all lines (messages) in a campfire
    public func listLines(campfireId: Int, options: ListLinesCampfireOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<CampfireLine> {
        var queryItems: [URLQueryItem] = []
        if let sort = options?.sort {
            queryItems.append(URLQueryItem(name: "sort", value: sort))
        }
        if let direction = options?.direction {
            queryItems.append(URLQueryItem(name: "direction", value: direction))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Campfires", operation: "ListCampfireLines", resourceType: "campfire_line", isMutation: false, resourceId: campfireId),
            path: "/chats/\(campfireId)/lines.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListCampfireLines"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listLines` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listLinesPage(campfireId: Int, options: ListLinesPageCampfireOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<CampfireLine> {
        var queryItems: [URLQueryItem] = []
        if let sort = options?.sort {
            queryItems.append(URLQueryItem(name: "sort", value: sort))
        }
        if let direction = options?.direction {
            queryItems.append(URLQueryItem(name: "direction", value: direction))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Campfires", operation: "ListCampfireLines", resourceType: "campfire_line", isMutation: false, resourceId: campfireId),
            path: "/chats/\(campfireId)/lines.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListCampfireLines"),
            requestOptions: requestOptions
        )
    }

    /// List uploaded files in a campfire
    public func listUploads(campfireId: Int, options: ListUploadsCampfireOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<CampfireLine> {
        var queryItems: [URLQueryItem] = []
        if let sort = options?.sort {
            queryItems.append(URLQueryItem(name: "sort", value: sort))
        }
        if let direction = options?.direction {
            queryItems.append(URLQueryItem(name: "direction", value: direction))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Campfires", operation: "ListCampfireUploads", resourceType: "campfire_upload", isMutation: false, resourceId: campfireId),
            path: "/chats/\(campfireId)/uploads.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListCampfireUploads"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listUploads` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listUploadsPage(campfireId: Int, options: ListUploadsPageCampfireOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<CampfireLine> {
        var queryItems: [URLQueryItem] = []
        if let sort = options?.sort {
            queryItems.append(URLQueryItem(name: "sort", value: sort))
        }
        if let direction = options?.direction {
            queryItems.append(URLQueryItem(name: "direction", value: direction))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Campfires", operation: "ListCampfireUploads", resourceType: "campfire_upload", isMutation: false, resourceId: campfireId),
            path: "/chats/\(campfireId)/uploads.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListCampfireUploads"),
            requestOptions: requestOptions
        )
    }

    /// List all campfires across the account
    public func list(options: ListCampfireOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Campfire> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Campfires", operation: "ListCampfires", resourceType: "campfire", isMutation: false),
            path: "/chats.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListCampfires"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `list` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listPage(options: ListPageCampfireOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Campfire> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Campfires", operation: "ListCampfires", resourceType: "campfire", isMutation: false),
            path: "/chats.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListCampfires"),
            requestOptions: requestOptions
        )
    }

    /// List all chatbots for a campfire
    public func listChatbots(bucketId: Int, campfireId: Int, options: ListChatbotsCampfireOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Chatbot> {
        return try await requestPaginated(
            OperationInfo(service: "Campfires", operation: "ListChatbots", resourceType: "chatbot", isMutation: false, projectId: bucketId, resourceId: campfireId),
            path: "/buckets/\(bucketId)/chats/\(campfireId)/integrations.json",
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems) },
            retryConfig: Metadata.retryConfig(for: "ListChatbots"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listChatbots` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listChatbotsPage(bucketId: Int, campfireId: Int, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Chatbot> {
        return try await requestPage(
            OperationInfo(service: "Campfires", operation: "ListChatbots", resourceType: "chatbot", isMutation: false, projectId: bucketId, resourceId: campfireId),
            path: "/buckets/\(bucketId)/chats/\(campfireId)/integrations.json",
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListChatbots"),
            requestOptions: requestOptions
        )
    }

    /// Update an existing campfire line; the content is always treated as rich text (HTML).
    public func updateLine(campfireId: Int, lineId: Int, req: UpdateCampfireLineRequest, requestOptions: RequestOptions = .init()) async throws -> CampfireLine {
        return try await request(
            OperationInfo(service: "Campfires", operation: "UpdateCampfireLine", resourceType: "campfire_line", isMutation: true, resourceId: lineId),
            method: "PUT",
            path: "/chats/\(campfireId)/lines/\(lineId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateCampfireLine"),
            requestOptions: requestOptions
        )
    }

    /// Update an existing chatbot
    public func updateChatbot(bucketId: Int, campfireId: Int, chatbotId: Int, req: UpdateChatbotRequest, requestOptions: RequestOptions = .init()) async throws -> Chatbot {
        return try await request(
            OperationInfo(service: "Campfires", operation: "UpdateChatbot", resourceType: "chatbot", isMutation: true, projectId: bucketId, resourceId: chatbotId),
            method: "PUT",
            path: "/buckets/\(bucketId)/chats/\(campfireId)/integrations/\(chatbotId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateChatbot"),
            requestOptions: requestOptions
        )
    }
}

extension CampfiresService: CampfiresServiceProtocol {}
