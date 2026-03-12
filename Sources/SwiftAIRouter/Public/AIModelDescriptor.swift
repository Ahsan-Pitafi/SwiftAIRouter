import Foundation

/// Describes a model and the routing signals used to select it.
public struct AIModelDescriptor: Hashable, Codable, Sendable {
    public let id: String
    public let capabilities: Set<AIModelCapability>
    public let estimatedLatencyMs: Int
    public let estimatedCostScore: Int

    public init(
        id: String,
        capabilities: Set<AIModelCapability>,
        estimatedLatencyMs: Int = 400,
        estimatedCostScore: Int = 50
    ) {
        self.id = id
        self.capabilities = capabilities
        self.estimatedLatencyMs = estimatedLatencyMs
        self.estimatedCostScore = estimatedCostScore
    }
}
