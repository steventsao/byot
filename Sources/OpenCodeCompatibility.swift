import Foundation

enum OpenCodeCompatibility: Equatable, Sendable {
    case compatible(isVerifiedBaseline: Bool)
    case degraded(reason: String)
    case unsupported(reason: String)
}

enum OpenCodeCompatibilityEvaluator {
    // Contract baseline pinned by issue #71: this client was verified end to end
    // against the installed OpenCode CLI and @opencode-ai/sdk 1.18.10.
    static let verifiedBaseline = OpenCodeServerVersion(major: 1, minor: 18, patch: 10)

    // Conservative floor: this client's contract (legacy project/session/event
    // routes with selective v2 fallbacks, plus /global/health and
    // /experimental/capabilities negotiation) is only proven across the 1.18.x
    // line, so 1.18.0 is the minimum. 1.18.0–1.18.9 are degraded but usable
    // after the core project route succeeds; 1.17.x and older are rejected
    // instead of probed per feature with 404s.
    static let minimumSupported = OpenCodeServerVersion(major: 1, minor: 18, patch: 0)

    static func evaluate(
        health: OpenCodeHealth,
        serverProtocol: OpenCodeServerProtocol
    ) -> OpenCodeCompatibility {
        // Mirrors the official OpenCode app (packages/app/src/runtime/server/
        // health-machine.ts): a v2 server that answers /api/info is healthy, with
        // no degraded tier and no version gate. Missing v2 features are gated per
        // feature from the server's openapi, not here. The v1 version rules below
        // don't apply to v2 version strings.
        if serverProtocol == .v2 {
            guard health.healthy else { return evaluate(health: health) }
            return .compatible(isVerifiedBaseline: false)
        }
        return evaluate(health: health)
    }

    static func evaluate(health: OpenCodeHealth) -> OpenCodeCompatibility {
        guard health.healthy else {
            return .unsupported(
                reason: String(localized: "OpenCode reported an unhealthy status. Restart the server and try again.")
            )
        }
        guard let version = OpenCodeServerVersion(parsing: health.version) else {
            return .degraded(
                reason: String(localized: "OpenCode reported an unrecognized version “\(health.version)”.")
            )
        }
        if version.major == 0 {
            return .unsupported(reason: openCode2Reason(version: health.version))
        }
        guard version >= minimumSupported else {
            return .unsupported(
                reason: String(localized: "OpenCode \(version.description) is older than the minimum supported \(minimumSupported.description). Upgrade to \(verifiedBaseline.description) or later.")
            )
        }
        if version == verifiedBaseline {
            return .compatible(isVerifiedBaseline: true)
        }
        if version > verifiedBaseline {
            return .compatible(isVerifiedBaseline: false)
        }
        return .degraded(
            reason: String(localized: "OpenCode \(version.description) is older than the verified \(verifiedBaseline.description) baseline.")
        )
    }

    private static func openCode2Reason(version: String) -> String {
        String(localized: "OpenCode 2 (\(version)) is not supported. This app requires OpenCode \(minimumSupported.description)+ (v1).")
    }
}
