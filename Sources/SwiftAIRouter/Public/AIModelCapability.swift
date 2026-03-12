import Foundation

/// Capabilities that a model can advertise to the router.
public enum AIModelCapability: String, CaseIterable, Codable, Hashable, Sendable {
    case textGeneration
    case streaming
    case jsonOutput
    case vision
    case reasoning
    case toolCalling
}
