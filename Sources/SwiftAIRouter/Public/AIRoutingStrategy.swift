import Foundation

/// Strategy used by the router to rank compatible providers.
public enum AIRoutingStrategy: Equatable, Sendable {
    case balanced
    case lowestLatency
    case lowestCost
    case highestCapability
    case providerPriority([AIProviderKind])
}
