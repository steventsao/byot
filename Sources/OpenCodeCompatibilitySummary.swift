import Foundation

enum OpenCodeCompatibilityState: String, Codable, Sendable {
    case compatible
    case degraded
    case unsupported
}

struct OpenCodeCompatibilitySummary: Codable, Equatable, Sendable {
    var state: OpenCodeCompatibilityState
    var serverVersion: String?
    var isVerifiedBaseline: Bool
    var capabilitiesAvailable: Bool
    var advertisedCapabilities: [String]
    var detail: String?
    // Optional so profiles saved before this field existed still decode (as v1).
    var serverProtocol: OpenCodeServerProtocol?

    init(
        verdict: OpenCodeCompatibility,
        health: OpenCodeHealth,
        capabilityProbe: OpenCodeCapabilityProbeResult,
        serverProtocol: OpenCodeServerProtocol = .v1
    ) {
        serverVersion = health.version
        self.serverProtocol = serverProtocol
        switch verdict {
        case .compatible(let isVerifiedBaseline):
            state = .compatible
            self.isVerifiedBaseline = isVerifiedBaseline
            // The 1.18.10 baseline is a v1 contract; "newer than the baseline"
            // means nothing for an OpenCode 2 server.
            detail = isVerifiedBaseline || serverProtocol == .v2
                ? nil
                : String(localized: "OpenCode \(health.version) is newer than the verified \(OpenCodeCompatibilityEvaluator.verifiedBaseline.description) baseline.")
        case .degraded(let reason):
            state = .degraded
            isVerifiedBaseline = false
            detail = reason
        case .unsupported(let reason):
            state = .unsupported
            isVerifiedBaseline = false
            detail = reason
        }
        switch capabilityProbe {
        case .available(let capabilities):
            capabilitiesAvailable = true
            advertisedCapabilities = capabilities.advertisedIdentifiers
        case .unavailable:
            capabilitiesAvailable = false
            advertisedCapabilities = []
        }
    }

    var stateTitle: String {
        switch state {
        case .compatible:
            if serverProtocol == .v2 {
                String(localized: "Compatible (OpenCode 2)")
            } else if isVerifiedBaseline {
                String(localized: "Compatible (verified baseline)")
            } else {
                String(localized: "Compatible (newer, unverified)")
            }
        case .degraded:
            String(localized: "Degraded (usable with limits)")
        case .unsupported:
            String(localized: "Unsupported")
        }
    }

    var redactedSummary: String {
        var parts = ["OpenCode \(serverVersion ?? String(localized: "unknown version"))", stateTitle]
        if let detail, !detail.isEmpty {
            parts.append(detail)
        }
        if capabilitiesAvailable {
            if advertisedCapabilities.isEmpty {
                parts.append(String(localized: "capabilities: advertised"))
            } else {
                let shown = advertisedCapabilities.prefix(6).joined(separator: ", ")
                let remaining = advertisedCapabilities.count - 6
                parts.append(
                    remaining > 0
                        ? String(localized: "capabilities: \(shown), +\(remaining) more")
                        : String(localized: "capabilities: \(shown)")
                )
            }
        } else {
            parts.append(String(localized: "capabilities: unavailable"))
        }
        return parts.joined(separator: " · ")
    }
}
