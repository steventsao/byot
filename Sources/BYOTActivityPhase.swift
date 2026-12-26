import Foundation

/// Product-level activity semantics. Screens map their domain state here so
/// animation choices, language, color, accessibility, and energy use stay
/// consistent across native agents and OpenCode.
enum BYOTActivityPhase: String, CaseIterable, Identifiable, Sendable {
    case connecting
    case reconnecting
    case loading
    case thinking
    case working
    case waiting
    case queued
    case retrying
    case completed
    case failed

    var id: String { rawValue }

    var defaultTitle: String {
        switch self {
        case .connecting: String(localized: "Connecting")
        case .reconnecting: String(localized: "Reconnecting")
        case .loading: String(localized: "Loading")
        case .thinking: String(localized: "Thinking")
        case .working: String(localized: "Working")
        case .waiting: String(localized: "Waiting")
        case .queued: String(localized: "Queued")
        case .retrying: String(localized: "Retrying")
        case .completed: String(localized: "Complete")
        case .failed: String(localized: "Failed")
        }
    }

    var animationStyle: BYOTActivityAnimationStyle {
        switch self {
        case .thinking, .working:
            .wave
        case .connecting, .reconnecting, .loading, .retrying:
            .steppedOrbit
        case .waiting, .queued, .completed, .failed:
            .none
        }
    }

    var tone: BYOTActivityTone {
        switch self {
        case .connecting, .loading, .thinking, .working:
            .accent
        case .reconnecting, .retrying:
            .warning
        case .waiting, .queued:
            .muted
        case .completed:
            .success
        case .failed:
            .error
        }
    }

    var staticSystemImage: String {
        switch self {
        case .connecting, .reconnecting: "arrow.triangle.2.circlepath"
        case .loading: "ellipsis"
        case .thinking: "sparkles"
        case .working: "gearshape.2"
        case .waiting: "hand.raised.fill"
        case .queued: "clock"
        case .retrying: "arrow.clockwise"
        case .completed: "checkmark.circle.fill"
        case .failed: "exclamationmark.circle.fill"
        }
    }

    func accessibilityDescription(title: String? = nil, detail: String? = nil) -> String {
        [title ?? defaultTitle, detail]
            .compactMap { value in
                guard let value else { return nil }
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.isEmpty ? nil : trimmed
            }
            .joined(separator: ", ")
    }
}

enum BYOTActivityAnimationStyle: Equatable, Sendable {
    case wave
    case steppedOrbit
    case none
}

enum BYOTActivityTone: Equatable, Sendable {
    case accent
    case muted
    case warning
    case success
    case error
}
