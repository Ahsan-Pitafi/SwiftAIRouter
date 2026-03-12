import Foundation

/// Configuration injected by the integrator for each provider.
public struct AIProviderConfiguration: Hashable, Sendable {
    public let provider: AIProviderKind
    public let apiKey: String
    public let baseURL: URL
    public let supportedModels: [AIModelDescriptor]
    public let defaultHeaders: [String: String]

    public init(
        provider: AIProviderKind,
        apiKey: String,
        baseURL: URL,
        supportedModels: [AIModelDescriptor],
        defaultHeaders: [String: String] = [:]
    ) {
        self.provider = provider
        self.apiKey = apiKey
        self.baseURL = baseURL
        self.supportedModels = supportedModels
        self.defaultHeaders = defaultHeaders
    }
}
