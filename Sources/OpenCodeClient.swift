import Foundation

/// Composition root and normalized service facade. Each instance builds one
/// connection scope; value copies share its negotiation and transport services.
struct OpenCodeClient: Sendable {
    let profile: OpenCodeServerProfile
    let transport: any OpenCodeHTTPTransport
    /// This server's last-known sessions and transcripts on this device, if caching is on.
    let offlineCache: OpenCodeOfflineCacheScope?
    private let connection: OpenCodeConnection
    private let actions: OpenCodeActions

    init(
        profile: OpenCodeServerProfile,
        password: String,
        session: URLSession = .shared,
        serverProtocol: OpenCodeServerProtocol? = nil,
        offlineCache: OpenCodeOfflineCache? = .shared
    ) {
        self.init(
            profile: profile,
            transport: OpenCodeTransport(profile: profile, password: password, session: session),
            serverProtocol: serverProtocol,
            offlineCache: offlineCache
        )
    }

    init(
        profile: OpenCodeServerProfile, transport: any OpenCodeHTTPTransport,
        serverProtocol: OpenCodeServerProtocol? = nil,
        offlineCache: OpenCodeOfflineCache? = .shared
    ) {
        self.profile = profile
        self.transport = transport
        self.offlineCache = offlineCache.map { OpenCodeOfflineCacheScope(cache: $0, profile: profile) }
        actions = OpenCodeActions(transport: transport)
        connection = OpenCodeConnection(
            source: OpenCodeLiveConnectionSource(transport: transport, profile: profile),
            serverProtocol: serverProtocol
        )
    }

    func probeServer() async throws -> OpenCodeServerProbe {
        try await connection.probe()
    }

    /// The negotiated adapter. The first success per saved server and app
    /// launch records the anonymous `server_connected` event.
    private func negotiatedAdapter() async throws -> any OpenCodeProtocolAdapting {
        let adapter = try await connection.adapter()
        BYOTTelemetry.shared.recordServerConnected(profile: profile, serverProtocol: adapter.serverProtocol)
        return adapter
    }

    /// The protocol this connection has settled on, without probing; nil
    /// before the first successful probe or while a refresh re-probes.
    func negotiatedProtocol() async -> OpenCodeServerProtocol? {
        await connection.negotiatedProtocol
    }

    func health() async throws -> OpenCodeHealth {
        try await transport.get(["global", "health"], query: [])
    }

    func experimentalCapabilities() async throws -> OpenCodeCapabilityProbeResult {
        do {
            let capabilities: OpenCodeCapabilities = try await transport.get(
                ["experimental", "capabilities"],
                query: []
            )
            return .available(capabilities)
        } catch let error as OpenCodeConnectionError where error.isUnsupportedRoute {
            return .unavailable
        }
    }

    func probeCompatibility() async throws -> OpenCodeCompatibilitySummary {
        let probe = try await connection.probe()
        let verdict = OpenCodeCompatibilityEvaluator.evaluate(
            health: probe.health,
            serverProtocol: probe.protocol
        )
        if case .unsupported = verdict {
            return OpenCodeCompatibilitySummary(
                verdict: verdict,
                health: probe.health,
                capabilityProbe: .unavailable,
                serverProtocol: probe.protocol
            )
        }
        let capabilityProbe =
            probe.protocol == .v1
            ? try await experimentalCapabilities()
            : .unavailable
        return OpenCodeCompatibilitySummary(
            verdict: verdict,
            health: probe.health,
            capabilityProbe: capabilityProbe,
            serverProtocol: probe.protocol
        )
    }

    func capabilities() async throws -> OpenCodeProtocolCapabilities {
        try await negotiatedAdapter().capabilities
    }

    func featureContext() async throws -> OpenCodeFeatureContext {
        let adapter = try await negotiatedAdapter()
        return OpenCodeFeatureContext(
            serverProtocol: adapter.serverProtocol, schema: adapter.apiSchema,
            transport: transport, profile: profile)
    }

    func listProjects() async throws -> [OpenCodeProject] {
        try await negotiatedAdapter().listProjects()
    }

    func listSessions(directory: String) async throws -> [OpenCodeSession] {
        try await negotiatedAdapter().listSessions(directory: directory)
    }

    func createSession(directory: String, title: String?) async throws -> OpenCodeSession {
        let adapter = try await negotiatedAdapter()
        let session = try await adapter.createSession(directory: directory, title: title)
        BYOTTelemetry.shared.record(.sessionStarted, ["server_protocol": adapter.serverProtocol.rawValue])
        return session
    }

    func connectedProviderModels(
        directory: String,
        workspace: String? = nil
    ) async throws -> [OpenCodeProviderModels] {
        try await negotiatedAdapter().connectedProviderModels(directory: directory, workspace: workspace)
    }

    func messages(
        sessionID: String,
        directory: String,
        workspace: String? = nil
    ) async throws -> [OpenCodeMessageEnvelope] {
        try await negotiatedAdapter().messages(
            sessionID: sessionID, directory: directory, workspace: workspace)
    }

    func sendMessage(
        sessionID: String,
        directory: String,
        workspace: String? = nil,
        model: OpenCodeModelOption? = nil,
        text: String,
        attachments: [OpenCodePromptAttachment] = [],
        promptID: UUID = UUID()
    ) async throws {
        try await negotiatedAdapter().sendMessage(
            sessionID: sessionID, directory: directory, workspace: workspace, model: model, text: text,
            attachments: attachments, promptID: promptID)
    }

    @discardableResult
    func abort(
        sessionID: String,
        directory: String,
        workspace: String? = nil
    ) async throws -> Bool {
        try await negotiatedAdapter().abortSession(
            sessionID: sessionID, directory: directory, workspace: workspace)
    }

    func diffs(
        sessionID: String,
        directory: String,
        workspace: String? = nil
    ) async throws -> [OpenCodeDiff] {
        try await negotiatedAdapter().diffs(sessionID: sessionID, directory: directory, workspace: workspace)
    }

    func sessionStatuses(
        directory: String,
        workspace: String? = nil
    ) async throws -> [String: OpenCodeSessionStatus] {
        try await negotiatedAdapter().sessionStatuses(directory: directory, workspace: workspace)
    }

    func permissions(directory: String, workspace: String? = nil) async throws -> [OpenCodePermissionRequest]
    {
        if try await negotiatedAdapter().serverProtocol == .v2 { return [] }
        return try await actions.permissions(directory: directory, workspace: workspace)
    }

    func questions(directory: String, workspace: String? = nil) async throws -> [OpenCodeQuestionRequest] {
        if try await negotiatedAdapter().serverProtocol == .v2 { return [] }
        return try await actions.questions(directory: directory, workspace: workspace)
    }

    func v2Permissions(sessionID: String) async throws -> [OpenCodePermissionRequest] {
        try await actions.v2Permissions(sessionID: sessionID)
    }

    func v2Questions(sessionID: String) async throws -> [OpenCodeQuestionRequest] {
        let usesForms = try await negotiatedAdapter().usesForms
        return try await actions.v2Questions(sessionID: sessionID, usesForms: usesForms)
    }

    func reply(
        to permission: OpenCodePermissionRequest, directory: String, workspace: String? = nil,
        reply: OpenCodePermissionReply
    ) async throws {
        var field = "reply"
        if permission.resolvedAPIVersion == .v2 {
            field = OpenCodeV2Contract.permissionReplyField(try await negotiatedAdapter().apiSchema)
        }
        try await actions.reply(to: permission, directory: directory, workspace: workspace, reply: reply, v2ReplyField: field)
    }

    func answer(
        _ question: OpenCodeQuestionRequest, directory: String, workspace: String? = nil, answers: [[String]]
    ) async throws {
        try await actions.answer(question, directory: directory, workspace: workspace, answers: answers)
    }

    func reject(_ question: OpenCodeQuestionRequest, directory: String, workspace: String? = nil) async throws
    {
        var deletes = false
        if question.form != nil {
            deletes = OpenCodeV2Contract.cancelsFormsWithDelete(try await negotiatedAdapter().apiSchema)
        }
        try await actions.reject(question, directory: directory, workspace: workspace, cancelsFormWithDelete: deletes)
    }

    func events(
        directory: String,
        workspace: String? = nil
    ) -> AsyncThrowingStream<OpenCodeEvent, Error> {
        events { $0.eventRoute(directory: directory, workspace: workspace) }
    }

    /// The session list's single server-wide stream (every project at once).
    func sessionListEvents() -> AsyncThrowingStream<OpenCodeEvent, Error> {
        events { $0.sessionListEventRoute }
    }

    /// Sessions waiting on a permission or question in `directory`, keyed by
    /// session with the pending request IDs. Nil on v2 servers that list
    /// requests per session only.
    func pendingInputRequests(directory: String) async throws -> [String: Set<String>]? {
        let adapter = try await negotiatedAdapter()
        if adapter.serverProtocol == .v2 {
            guard adapter.listsPendingRequestsByLocation else { return nil }
            return try await actions.v2PendingRequests(directory: directory)
        }
        async let permissions = actions.permissions(directory: directory)
        // Questions arrived after permissions; an older server without them still flags permissions.
        async let questions = Self.unlessUnsupported { try await actions.questions(directory: directory) }
        var result: [String: Set<String>] = [:]
        for request in try await permissions { result[request.sessionID, default: []].insert(request.id) }
        for request in try await questions ?? [] { result[request.sessionID, default: []].insert(request.id) }
        return result
    }

    /// One session's pending request IDs on v2, for sessions no directory
    /// listing covered; v1 answers per directory instead.
    func pendingInputRequests(sessionID: String) async throws -> Set<String>? {
        guard try await negotiatedAdapter().serverProtocol == .v2 else { return nil }
        async let permissions = v2Permissions(sessionID: sessionID)
        async let questions = v2Questions(sessionID: sessionID)
        return Set(try await permissions.map(\.id)).union(try await questions.map(\.id))
    }

    func parentSessionID(of sessionID: String, directory: String?) async throws -> String? {
        try await negotiatedAdapter().session(id: sessionID, directory: directory).parentID
    }

    private static func unlessUnsupported<Value: Sendable>(
        _ operation: @Sendable () async throws -> Value
    ) async throws -> Value? {
        do { return try await operation() }
        catch let error as OpenCodeConnectionError where error.isUnsupportedRoute { return nil }
    }

    private func events(
        route: @escaping @Sendable (any OpenCodeProtocolAdapting) -> OpenCodeEventRoute
    ) -> AsyncThrowingStream<OpenCodeEvent, Error> {
        AsyncThrowingStream(bufferingPolicy: .bufferingNewest(OpenCodeEventStream.bufferLimit)) {
            continuation in
            let task = Task {
                do {
                    let route = try await route(negotiatedAdapter())
                    for try await event in transport.events(path: route.path, query: route.query) {
                        try Task.checkCancellation()
                        guard try OpenCodeEventStream.yieldEvent(event, to: continuation) else { return }
                    }
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { @Sendable _ in task.cancel() }
        }
    }

}
