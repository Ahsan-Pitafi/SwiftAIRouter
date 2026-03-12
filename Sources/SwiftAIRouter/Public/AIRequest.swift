import Foundation

/// Unified request model accepted by `AIRouter`.
public struct AIRequest: Hashable, Sendable {
    public var prompt: String
    public var systemInstruction: String?
    public var temperature: Double?
    public var maxTokens: Int?
    public var preferredProvider: AIProviderKind?
    public var preferredModel: String?
    public var requiredCapabilities: Set<AIModelCapability>
    public var expectsJSON: Bool
    public var metadata: [String: String]

    public init(
        prompt: String,
        systemInstruction: String? = nil,
        temperature: Double? = nil,
        maxTokens: Int? = nil,
        preferredProvider: AIProviderKind? = nil,
        preferredModel: String? = nil,
        requiredCapabilities: Set<AIModelCapability> = [.textGeneration],
        expectsJSON: Bool = false,
        metadata: [String: String] = [:]
    ) {
        self.prompt = prompt
        self.systemInstruction = systemInstruction
        self.temperature = temperature
        self.maxTokens = maxTokens
        self.preferredProvider = preferredProvider
        self.preferredModel = preferredModel
        self.requiredCapabilities = requiredCapabilities
        self.expectsJSON = expectsJSON
        self.metadata = metadata
    }
}
