import Foundation

/// Supported AI provider families.
public enum AIProviderKind: String, CaseIterable, Codable, Sendable {
    case openAI
    case anthropic
    case google
    case custom
}
