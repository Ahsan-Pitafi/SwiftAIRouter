import Foundation

/// Selected provider and model for a request.
public struct AIRouteDecision: Hashable, Sendable {
    public let provider: AIProviderKind
    public let model: String
    public let reason: String
    public let isFallback: Bool

    public init(provider: AIProviderKind, model: String, reason: String, isFallback: Bool) {
        self.provider = provider
        self.model = model
        self.reason = reason
        self.isFallback = isFallback
    }
}
