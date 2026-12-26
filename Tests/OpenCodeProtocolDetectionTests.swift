import Foundation
import Testing
@testable import byot

@Suite("OpenCode v1/v2 protocol detection (#12, #19)")
struct OpenCodeProtocolDetectionTests {
    @Test("Current minimal v2 health is automatically detected and is usable")
    func currentMinimalV2Health() async throws {
        let (client, stub) = makeStubbedClient(responses: [
            "/global/health": .html("<!doctype html><html></html>"),
            "/api/health": .json(#"{"healthy":true}"#),
        ])
        let probe = try await client.probeServer()
        #expect(probe.protocol == .v2)
        let verdict = OpenCodeCompatibilityEvaluator.evaluate(
            health: probe.health, serverProtocol: probe.protocol
        )
        if case .unsupported = verdict { Issue.record("Healthy v2 must be usable") }
        #expect(stub.recordedPaths() == ["/global/health", "/api/health"])
    }

    @Test("v1 server: JSON /global/health detects v1 and never probes /api/health")
    func detectsV1FromGlobalHealth() async throws {
        let (client, stub) = makeStubbedClient(responses: [
            "/global/health": .json(#"{"healthy":true,"version":"1.18.18"}"#),
        ])

        let probe = try await client.probeServer()

        #expect(probe.protocol == .v1)
        #expect(probe.health == OpenCodeHealth(healthy: true, version: "1.18.18"))
        #expect(stub.recordedPaths() == ["/global/health"])
    }

    @Test("v1 server reporting unhealthy still detects v1 so the verdict can explain it")
    func detectsUnhealthyV1() async throws {
        let (client, _) = makeStubbedClient(responses: [
            "/global/health": .json(#"{"healthy":false,"version":"1.18.10"}"#),
        ])

        let probe = try await client.probeServer()

        #expect(probe.protocol == .v1)
        #expect(probe.health.healthy == false)
    }

    @Test("v2 server: HTML on /global/health falls through to JSON /api/health with pid")
    func detectsV2PastHTMLTrap() async throws {
        let (client, stub) = makeStubbedClient(responses: [
            "/global/health": .html("<!doctype html><html><title>OpenCode</title></html>"),
            "/api/health": .json(#"{"healthy":true,"version":"0.0.0-beta-17595","pid":69310}"#),
        ])

        let probe = try await client.probeServer()

        #expect(probe.protocol == .v2)
        #expect(probe.health.version == "0.0.0-beta-17595")
        #expect(stub.recordedPaths() == ["/global/health", "/api/health"])
    }

    @Test("v2 server: 404 on /global/health still detects v2 via /api/health")
    func detectsV2WhenGlobalHealthMissing() async throws {
        let (client, _) = makeStubbedClient(responses: [
            "/api/health": .json(#"{"healthy":true,"version":"0.0.0-beta-17595","pid":69310}"#),
        ])

        let probe = try await client.probeServer()

        #expect(probe.protocol == .v2)
    }

    @Test("OpenCode 2.0 release: no /api/health, so /api/info detects v2")
    func detectsV2ReleaseFromServerInfo() async throws {
        // Recorded from a real `opencode serve` 2.0.32: /global/health is the
        // web UI, /api/health is 404, and server.info answers.
        let (client, stub) = makeStubbedClient(responses: [
            "/global/health": .html("<!doctype html><html><title>OpenCode</title></html>"),
            "/api/info": .json(
                #"{"version":"2.0.32","pid":17095,"urls":["http://127.0.0.1:4296"],"capabilities":{"persistentPty":true}}"#
            ),
        ])

        let probe = try await client.probeServer()

        #expect(probe.protocol == .v2)
        #expect(probe.health == OpenCodeHealth(healthy: true, version: "2.0.32"))
        #expect(stub.recordedPaths() == ["/global/health", "/api/health", "/api/info"])
    }

    @Test("OpenCode 2.0 release with a wrong password surfaces a credentials error")
    func serverInfoAuthFailureSurfacesCredentialsError() async throws {
        let (client, _) = makeStubbedClient(responses: [
            "/global/health": .html("<!doctype html><html></html>"),
            "/api/info": .json(
                #"{"_tag":"UnauthorizedError","message":"Authentication required"}"#,
                statusCode: 401
            ),
        ])

        do {
            _ = try await client.probeServer()
            Issue.record("Expected httpStatus(401)")
        } catch let error as OpenCodeConnectionError {
            guard case .httpStatus(401, _) = error else {
                Issue.record("Expected httpStatus(401), got \(error)")
                return
            }
        }
    }

    @Test("ambiguous /api/health without pid but healthy:true maps to v1 (mirrors desktop)")
    func ambiguousAPIHealthMapsToV1() async throws {
        let (client, _) = makeStubbedClient(responses: [
            "/global/health": .html("<!doctype html><html></html>"),
            "/api/health": .json(#"{"healthy":true,"version":"1.18.18"}"#),
        ])

        let probe = try await client.probeServer()

        #expect(probe.protocol == .v1)
    }

    @Test("server returning HTML for both health routes is not a usable server")
    func htmlEverywhereThrows() async throws {
        let (client, _) = makeStubbedClient(responses: [
            "/global/health": .html("<!doctype html><html></html>"),
            "/api/health": .html("<!doctype html><html></html>"),
        ])

        await #expect(throws: OpenCodeConnectionError.self) {
            _ = try await client.probeServer()
        }
    }

    @Test("401 on both health routes surfaces a credentials error, not invalid response")
    func authFailureSurfacesCredentialsError() async throws {
        let (client, _) = makeStubbedClient(responses: [
            "/global/health": .init(statusCode: 401, body: Data(), contentType: nil),
            "/api/health": .json(
                #"{"_tag":"UnauthorizedError","message":"Authentication required"}"#,
                statusCode: 401
            ),
        ])

        do {
            _ = try await client.probeServer()
            Issue.record("Expected httpStatus(401)")
        } catch let error as OpenCodeConnectionError {
            guard case .httpStatus(401, _) = error else {
                Issue.record("Expected httpStatus(401), got \(error)")
                return
            }
            #expect(error.errorDescription == "OpenCode rejected the username or password. If you paired with a code, scan a new one.")
        }
    }

    @Test("server errors on both health routes surface the HTTP status")
    func serverErrorSurfacesStatus() async throws {
        let (client, _) = makeStubbedClient(responses: [
            "/global/health": .json(#"{"message":"boom"}"#, statusCode: 500),
            "/api/health": .json(#"{"message":"boom"}"#, statusCode: 500),
        ])

        do {
            _ = try await client.probeServer()
            Issue.record("Expected httpStatus(500)")
        } catch let error as OpenCodeConnectionError {
            guard case .httpStatus(500, _) = error else {
                Issue.record("Expected httpStatus(500), got \(error)")
                return
            }
        }
    }

    @Test("v2 /api/health wrapped in a data envelope still detects v2")
    func detectsV2FromWrappedHealthEnvelope() async throws {
        let (client, _) = makeStubbedClient(responses: [
            "/global/health": .html("<!doctype html><html></html>"),
            "/api/health": .json(
                #"{"data":{"healthy":true,"version":"0.0.0-beta-18001","pid":4242}}"#
            ),
        ])

        let probe = try await client.probeServer()

        #expect(probe.protocol == .v2)
        #expect(probe.health.version == "0.0.0-beta-18001")
    }

    @Test("probes attach Basic auth credentials")
    func probesAttachCredentials() async throws {
        let (client, stub) = makeStubbedClient(responses: [
            "/global/health": .json(#"{"healthy":true,"version":"1.18.18"}"#),
        ])

        _ = try await client.probeServer()

        let authorization = try #require(stub.recordedAuthorization())
        #expect(
            authorization == "Basic \(Data("opencode:probe-secret".utf8).base64EncodedString())"
        )
    }

    @Test("200 text/html on a JSON route throws unexpectedContentType, not a decode error (#19)")
    func htmlOnJSONRouteThrowsContentTypeError() async throws {
        let (client, _) = makeStubbedClient(responses: [
            "/global/health": .html("<!doctype html><html><title>OpenCode</title></html>"),
        ])

        do {
            _ = try await client.health()
            Issue.record("Expected unexpectedContentType")
        } catch let error as OpenCodeConnectionError {
            guard case .unexpectedContentType(let path, _) = error else {
                Issue.record("Expected unexpectedContentType, got \(error)")
                return
            }
            #expect(path == "/global/health")
        }
    }

    @Test("HTML body without a JSON content-type still throws unexpectedContentType (#19)")
    func htmlBodyWithoutContentTypeHeaderThrowsContentTypeError() async throws {
        let (client, _) = makeStubbedClient(responses: [
            "/global/health": .init(
                statusCode: 200,
                body: Data("<!doctype html><html></html>".utf8),
                contentType: nil
            ),
        ])

        await #expect(throws: OpenCodeConnectionError.self) {
            _ = try await client.health()
        }
        do {
            _ = try await client.health()
            Issue.record("Expected unexpectedContentType")
        } catch let error as OpenCodeConnectionError {
            guard case .unexpectedContentType = error else {
                Issue.record("Expected unexpectedContentType, got \(error)")
                return
            }
        }
    }

    @Test("compatibility probe automatically accepts v2 without probing v1 capabilities")
    func compatibilityProbeAgainstV2Server() async throws {
        let (client, _) = makeStubbedClient(responses: [
            "/global/health": .html("<!doctype html><html></html>"),
            "/api/health": .json(#"{"healthy":true,"version":"0.0.0-beta-17595","pid":69310}"#),
        ])

        let summary = try await client.probeCompatibility()

        // #130: a healthy v2 server is compatible, whatever its version string.
        #expect(summary.state == .compatible)
        #expect(summary.serverVersion == "0.0.0-beta-17595")
        #expect(summary.serverProtocol == .v2)
        #expect(summary.detail == nil)
        #expect(summary.stateTitle == "Compatible (OpenCode 2)")
    }

    @Test("compatibility probe against an OpenCode 2 release is compatible, not degraded (#130)")
    func compatibilityProbeAgainstV2Release() async throws {
        let (client, stub) = makeStubbedClient(responses: [
            "/global/health": .html("<!doctype html><html><title>OpenCode</title></html>"),
            "/api/info": .json(#"{"version":"2.4.1","pid":17095,"urls":["http://127.0.0.1:4296"]}"#),
        ])

        let summary = try await client.probeCompatibility()

        #expect(summary.state == .compatible)
        #expect(summary.serverVersion == "2.4.1")
        #expect(summary.isVerifiedBaseline == false)
        #expect(summary.detail == nil)
        #expect(summary.redactedSummary.contains("newer than the verified") == false)
        #expect(stub.recordedPaths().contains("/experimental/capabilities") == false)
    }

    @Test("evaluator treats 0.x beta versions as OpenCode 2, not as an outdated v1")
    func evaluatorExplainsOpenCode2Beta() {
        let verdict = OpenCodeCompatibilityEvaluator.evaluate(
            health: OpenCodeHealth(healthy: true, version: "0.0.0-beta-17595")
        )

        guard case .unsupported(let reason) = verdict else {
            Issue.record("Expected unsupported, got \(verdict)")
            return
        }
        #expect(reason.contains("OpenCode 2"))
        #expect(reason.contains("Upgrade the OpenCode CLI") == false)
    }

    @Test("compatibility probe against v1 keeps the existing flow untouched")
    func compatibilityProbeAgainstV1Unchanged() async throws {
        let (client, stub) = makeStubbedClient(responses: [
            "/global/health": .json(#"{"healthy":true,"version":"1.18.10"}"#),
            "/experimental/capabilities": .json(#"{"backgroundSubagents":true}"#),
        ])

        let summary = try await client.probeCompatibility()

        #expect(summary.state == .compatible)
        #expect(stub.recordedPaths().contains("/experimental/capabilities"))
    }

    private func makeStubbedClient(
        responses: [String: OpenCodeProtocolStub.StubbedResponse]
    ) -> (OpenCodeClient, OpenCodeProtocolStub.Type) {
        OpenCodeProtocolStub.reset(responses)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [OpenCodeProtocolStub.self]
        let session = URLSession(configuration: configuration)
        let profile = OpenCodeServerProfile(
            name: "Detection stub",
            baseURL: "https://detect.example.test",
            username: "opencode"
        )
        return (
            OpenCodeClient(profile: profile, password: "probe-secret", session: session),
            OpenCodeProtocolStub.self
        )
    }
}

final class OpenCodeProtocolStub: URLProtocol, @unchecked Sendable {
    struct StubbedResponse {
        let statusCode: Int
        let body: Data
        let contentType: String?

        init(statusCode: Int, body: Data, contentType: String?) {
            self.statusCode = statusCode
            self.body = body
            self.contentType = contentType
        }

        static func json(_ body: String, statusCode: Int = 200) -> StubbedResponse {
            StubbedResponse(
                statusCode: statusCode,
                body: Data(body.utf8),
                contentType: "application/json"
            )
        }

        static func html(_ body: String, statusCode: Int = 200) -> StubbedResponse {
            StubbedResponse(
                statusCode: statusCode,
                body: Data(body.utf8),
                contentType: "text/html; charset=utf-8"
            )
        }
    }

    private static let stateLock = NSLock()
    nonisolated(unsafe) private static var responses: [String: StubbedResponse] = [:]
    nonisolated(unsafe) private static var requestedPaths: [String] = []
    nonisolated(unsafe) private static var lastAuthorization: String?

    static func reset(_ responses: [String: StubbedResponse]) {
        stateLock.lock()
        self.responses = responses
        requestedPaths = []
        lastAuthorization = nil
        stateLock.unlock()
    }

    static func recordedPaths() -> [String] {
        stateLock.lock()
        defer { stateLock.unlock() }
        return requestedPaths
    }

    static func recordedAuthorization() -> String? {
        stateLock.lock()
        defer { stateLock.unlock() }
        return lastAuthorization
    }

    override class func canInit(with request: URLRequest) -> Bool {
        request.url?.host == "detect.example.test"
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        Self.stateLock.lock()
        let stubbed = (request.url?.path).flatMap { Self.responses[$0] }
        if let path = request.url?.path {
            Self.requestedPaths.append(path)
        }
        Self.lastAuthorization = request.value(forHTTPHeaderField: "Authorization")
        Self.stateLock.unlock()

        let response = stubbed ?? .json(#"{"message":"not found"}"#, statusCode: 404)
        var headers: [String: String] = [:]
        if let contentType = response.contentType {
            headers["Content-Type"] = contentType
        }
        guard let url = request.url,
              let httpResponse = HTTPURLResponse(
                  url: url,
                  statusCode: response.statusCode,
                  httpVersion: "HTTP/1.1",
                  headerFields: headers
              )
        else {
            client?.urlProtocol(
                self,
                didFailWithError: OpenCodeConnectionError.invalidResponse
            )
            return
        }
        client?.urlProtocol(self, didReceive: httpResponse, cacheStoragePolicy: .notAllowed)
        if !response.body.isEmpty {
            client?.urlProtocol(self, didLoad: response.body)
        }
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() { }
}
