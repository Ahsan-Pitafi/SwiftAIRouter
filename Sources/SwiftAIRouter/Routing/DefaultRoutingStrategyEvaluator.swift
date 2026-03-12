import Foundation

struct ProviderRouteCandidate {
    let provider: AIProviderKind
    let model: AIModelDescriptor
}

/// Evaluates strategy-specific ordering for compatible provider candidates.
public final class DefaultRoutingStrategyEvaluator {
    public init() {}

    func chooseModel(
        from models: [AIModelDescriptor],
        request: AIRequest,
        strategy: AIRoutingStrategy
    ) -> AIModelDescriptor? {
        if let preferredModel = request.preferredModel,
           let matched = models.first(where: { $0.id == preferredModel }) {
            return matched
        }

        switch strategy {
        case .lowestLatency:
            return models.min(by: { $0.estimatedLatencyMs < $1.estimatedLatencyMs })
        case .lowestCost:
            return models.min(by: { $0.estimatedCostScore < $1.estimatedCostScore })
        case .highestCapability:
            return models.max(by: { $0.capabilities.count < $1.capabilities.count })
        case .balanced, .providerPriority:
            return models.min(by: { balancedScore(for: $0) < balancedScore(for: $1) })
        }
    }

    func order(
        _ candidates: [ProviderRouteCandidate],
        strategy: AIRoutingStrategy
    ) -> [ProviderRouteCandidate] {
        switch strategy {
        case .lowestLatency:
            return candidates.sorted { $0.model.estimatedLatencyMs < $1.model.estimatedLatencyMs }
        case .lowestCost:
            return candidates.sorted { $0.model.estimatedCostScore < $1.model.estimatedCostScore }
        case .highestCapability:
            return candidates.sorted { $0.model.capabilities.count > $1.model.capabilities.count }
        case .providerPriority(let priority):
            return candidates.sorted {
                priorityIndex(for: $0.provider, priority: priority) < priorityIndex(for: $1.provider, priority: priority)
            }
        case .balanced:
            return candidates.sorted { balancedScore(for: $0.model) < balancedScore(for: $1.model) }
        }
    }

    private func balancedScore(for model: AIModelDescriptor) -> Int {
        let capabilityBonus = model.capabilities.count * 5
        return (model.estimatedLatencyMs / 10) + model.estimatedCostScore - capabilityBonus
    }

    private func priorityIndex(for provider: AIProviderKind, priority: [AIProviderKind]) -> Int {
        priority.firstIndex(of: provider) ?? Int.max
    }
}
