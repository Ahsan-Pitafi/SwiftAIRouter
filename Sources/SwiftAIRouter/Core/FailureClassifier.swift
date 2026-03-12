import Foundation

/// Classification result used by retry and fallback logic.
public struct FailureClassification: Equatable, Sendable {
    public let isRetryable: Bool
    public let shouldFallback: Bool

    public init(isRetryable: Bool, shouldFallback: Bool) {
        self.isRetryable = isRetryable
        self.shouldFallback = shouldFallback
    }
}

/// Classifies failures for retry/fallback decisions.
public final class FailureClassifier {
    public init() {}

    public func classify(_ error: Error) -> FailureClassification {
        if let routerError = error as? AIRouterError {
            switch routerError {
            case .networkFailure:
                return FailureClassification(isRetryable: true, shouldFallback: true)
            case .providerRejectedRequest(let statusCode, _):
                guard let statusCode else {
                    return FailureClassification(isRetryable: false, shouldFallback: true)
                }

                if statusCode == 429 || (500...599).contains(statusCode) {
                    return FailureClassification(isRetryable: true, shouldFallback: true)
                }

                return FailureClassification(isRetryable: false, shouldFallback: true)
            case .invalidResponse:
                return FailureClassification(isRetryable: false, shouldFallback: true)
            case .unsupportedCapability, .streamingNotSupported, .providerNotConfigured:
                return FailureClassification(isRetryable: false, shouldFallback: true)
            case .requestEncodingFailed:
                return FailureClassification(isRetryable: false, shouldFallback: false)
            case .noCompatibleProvider, .fallbackExhausted:
                return FailureClassification(isRetryable: false, shouldFallback: false)
            }
        }

        if error is URLError {
            return FailureClassification(isRetryable: true, shouldFallback: true)
        }

        return FailureClassification(isRetryable: false, shouldFallback: true)
    }
}
