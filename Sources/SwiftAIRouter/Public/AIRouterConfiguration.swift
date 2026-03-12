import Foundation

/// Top-level router configuration.
public struct AIRouterConfiguration: Sendable {
    public let registeredProviders: [AIProviderConfiguration]
    public let defaultRoutingStrategy: AIRoutingStrategy
    public let timeout: TimeInterval
    public let retryPolicy: AIRetryPolicy
    public let isLoggingEnabled: Bool

    public init(
        registeredProviders: [AIProviderConfiguration],
        defaultRoutingStrategy: AIRoutingStrategy = .balanced,
        timeout: TimeInterval = 60,
        retryPolicy: AIRetryPolicy = AIRetryPolicy(),
        isLoggingEnabled: Bool = false
    ) {
        self.registeredProviders = registeredProviders
        self.defaultRoutingStrategy = defaultRoutingStrategy
        self.timeout = timeout
        self.retryPolicy = retryPolicy
        self.isLoggingEnabled = isLoggingEnabled
    }
}
