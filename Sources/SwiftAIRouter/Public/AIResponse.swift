import Foundation

/// Token accounting returned by a provider, when available.
public struct AITokenUsage: Hashable, Sendable {
    public let promptTokens: Int?
    public let completionTokens: Int?
    public let totalTokens: Int?

    public init(promptTokens: Int? = nil, completionTokens: Int? = nil, totalTokens: Int? = nil) {
        self.promptTokens = promptTokens
        self.completionTokens = completionTokens
        self.totalTokens = totalTokens
    }
}

/// Unified response returned by `AIRouter.send(request:)`.
public struct AIResponse: Sendable {
    public let provider: AIProviderKind
    public let model: String
    public let text: String
    public let latencyMs: Int
    public let tokenUsage: AITokenUsage?
    public let finishReason: String?
    public let rawPayload: Data?

    public init(
        provider: AIProviderKind,
        model: String,
        text: String,
        latencyMs: Int,
        tokenUsage: AITokenUsage? = nil,
        finishReason: String? = nil,
        rawPayload: Data? = nil
    ) {
        self.provider = provider
        self.model = model
        self.text = text
        self.latencyMs = latencyMs
        self.tokenUsage = tokenUsage
        self.finishReason = finishReason
        self.rawPayload = rawPayload
    }
}
