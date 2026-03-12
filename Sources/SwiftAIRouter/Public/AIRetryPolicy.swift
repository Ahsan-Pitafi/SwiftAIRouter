import Foundation

/// Retry behavior used before attempting fallback providers.
public struct AIRetryPolicy: Hashable, Sendable {
    public let maxRetriesPerProvider: Int
    public let baseDelayMs: UInt64

    public init(maxRetriesPerProvider: Int = 1, baseDelayMs: UInt64 = 150) {
        self.maxRetriesPerProvider = max(0, maxRetriesPerProvider)
        self.baseDelayMs = baseDelayMs
    }
}
