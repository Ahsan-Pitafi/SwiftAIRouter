import Foundation

/// Incremental streaming payload returned by `AIRouter.stream(request:)`.
public struct AIStreamChunk: Hashable, Sendable {
    public let delta: String
    public let provider: AIProviderKind
    public let model: String
    public let isFinal: Bool

    public init(delta: String, provider: AIProviderKind, model: String, isFinal: Bool) {
        self.delta = delta
        self.provider = provider
        self.model = model
        self.isFinal = isFinal
    }
}
