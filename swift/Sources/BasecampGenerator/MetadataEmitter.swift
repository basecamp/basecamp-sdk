import Foundation

// MARK: - Metadata Emitter

/// The operation a keyed create's idempotency-support probe sends (SPEC §13
/// "Idempotency Keys"): `GetMyProfile`, on the create's own account.
let idempotencyProbeOperationId = "GetMyProfile"

/// The probe's request as its generated service method sends it.
struct ProbeRequest {
    let serviceName: String
    let operationId: String
    let resourceType: String
    let isMutation: Bool
    let method: String
    let path: String

    init(serviceName: String, operationId: String, resourceType: String, isMutation: Bool, method: String, path: String) {
        self.serviceName = serviceName
        self.operationId = operationId
        self.resourceType = resourceType
        self.isMutation = isMutation
        self.method = method
        self.path = path
    }

    init(serviceName: String, op: ParsedOperation) {
        self.init(
            serviceName: serviceName, operationId: op.operationId, resourceType: op.resourceType,
            isMutation: op.isMutation, method: op.httpMethod.uppercased(), path: convertPath(op.path))
    }
}

/// Emits `Metadata.swift` with per-operation retry configurations, and the
/// probe's request, which core sends without the service's target in reach.
func emitMetadata(configs: [BehaviorRetryConfig], probe: ProbeRequest) -> String {
    var lines: [String] = []

    lines.append("// @generated from behavior-model.json \u{2014} do not edit directly")
    lines.append("import Foundation")
    lines.append("")
    // Every app links this table, whichever services it imports, so it is
    // written as data rather than code: a dictionary literal of RetryConfig
    // values compiles to one initializer building each entry and its retryOn
    // set (about 35 KB for 300 operations). Arrays of literals are emitted as
    // constant data, and the few distinct configurations are built once.
    func literal(_ config: BehaviorRetryConfig) -> String {
        let retryOnStr = config.retryOn.sorted().map(String.init).joined(separator: ", ")
        return "RetryConfig(maxAttempts: \(config.maxAttempts), baseDelayMs: \(config.baseDelayMs), backoff: .\(config.backoff), retryOn: [\(retryOnStr)])"
    }
    var distinct: [String] = []
    var indexOf: [String: Int] = [:]
    var entries: [(operationId: String, index: Int)] = []
    for config in configs {
        let text = literal(config)
        let index = indexOf[text] ?? {
            distinct.append(text)
            indexOf[text] = distinct.count - 1
            return distinct.count - 1
        }()
        entries.append((config.operationId, index))
    }
    precondition(distinct.count <= Int(UInt8.max), "more distinct retry configs than a UInt8 index holds")

    lines.append("package enum Metadata {")
    lines.append("    private static let distinctConfigs: [RetryConfig] = [")
    for text in distinct {
        lines.append("        \(text),")
    }
    lines.append("    ]")
    lines.append("")
    lines.append("    private static let operationIds: [String] = [")
    for entry in entries {
        lines.append("        \"\(entry.operationId)\",")
    }
    lines.append("    ]")
    lines.append("")
    lines.append("    /// Each operation's index into `distinctConfigs`, in `operationIds` order.")
    lines.append("    private static let configIndexes: [UInt8] = [")
    for chunk in stride(from: 0, to: entries.count, by: 20) {
        let row = entries[chunk..<min(chunk + 20, entries.count)].map { String($0.index) }.joined(separator: ", ")
        lines.append("        \(row),")
    }
    lines.append("    ]")
    lines.append("")
    lines.append("    private static let configs: [String: RetryConfig] = Dictionary(")
    lines.append("        uniqueKeysWithValues: zip(operationIds, configIndexes.map { distinctConfigs[Int($0)] }))")
    lines.append("")
    lines.append("    package static func retryConfig(for operationId: String) -> RetryConfig? {")
    lines.append("        configs[operationId]")
    lines.append("    }")
    lines.append("")

    // Every operation flagged `idempotent` in behavior-model.json (any HTTP
    // method). This matters only for POSTs: a POST listed here stays
    // retry-eligible even though POST is not naturally idempotent. Naturally
    // idempotent methods (GET/HEAD/PUT/DELETE) already retry via the method gate
    // in HTTPClient, so their entries here are redundant but harmless.
    let idempotentIds = configs.filter { $0.idempotent }.map { $0.operationId }.sorted()
    lines.append("    private static let idempotentOperations: Set<String> = [")
    for operationId in idempotentIds {
        lines.append("        \"\(operationId)\",")
    }
    lines.append("    ]")
    lines.append("")
    lines.append("    package static func isIdempotent(for operationId: String) -> Bool {")
    lines.append("        idempotentOperations.contains(operationId)")
    lines.append("    }")
    lines.append("")
    // The probe is the generated operation's own request, rendered here from
    // the spec: core holds the client that sends it, and the service's
    // generated method lives in a target core cannot import.
    lines.append("    /// `\(probe.operationId)` as the generated `\(probe.serviceName)` service sends it: the request")
    lines.append("    /// a keyed create's idempotency-support probe makes on the create's account")
    lines.append("    /// (SPEC §13 \"Idempotency Keys\"). Its path is relative to the account base.")
    lines.append("    package static let idempotencyProbe: (info: OperationInfo, method: String, path: String) = (")
    lines.append("        OperationInfo(service: \"\(probe.serviceName)\", operation: \"\(probe.operationId)\", "
        + "resourceType: \"\(probe.resourceType)\", isMutation: \(probe.isMutation)),")
    lines.append("        \"\(probe.method)\", \"\(probe.path)\")")
    lines.append("}")
    lines.append("")
    return lines.joined(separator: "\n")
}
