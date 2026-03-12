import Foundation

/// Errors produced by SwiftAIRouter.
public enum AIRouterError: Error, Equatable, Sendable {
    case noCompatibleProvider
    case providerNotConfigured(AIProviderKind)
    case requestEncodingFailed(String)
    case networkFailure(String)
    case providerRejectedRequest(statusCode: Int?, message: String)
    case invalidResponse(String)
    case fallbackExhausted(lastError: String)
    case streamingNotSupported
    case unsupportedCapability(AIModelCapability)
}
