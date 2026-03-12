import Foundation

/// Determines provider/model route order for a request.
public final class RoutingEngine {
    private let evaluator: DefaultRoutingStrategyEvaluator

    public init(evaluator: DefaultRoutingStrategyEvaluator = DefaultRoutingStrategyEvaluator()) {
        self.evaluator = evaluator
    }

    public func routeDecisions(
        for request: AIRequest,
        registry: ProviderRegistry,
        strategy: AIRoutingStrategy,
        requiresStreaming: Bool = false
    ) -> [AIRouteDecision] {
        var candidates: [ProviderRouteCandidate] = []

        for adapter in registry.allAdapters {
            let compatible = adapter.compatibleModels(for: request, requiresStreaming: requiresStreaming)
            guard let selectedModel = evaluator.chooseModel(from: compatible, request: request, strategy: strategy) else {
                continue
            }

            candidates.append(ProviderRouteCandidate(provider: adapter.kind, model: selectedModel))
        }

        guard !candidates.isEmpty else {
            return []
        }

        var ordered = evaluator.order(candidates, strategy: strategy)

        if let preferredProvider = request.preferredProvider,
           let preferredIndex = ordered.firstIndex(where: { $0.provider == preferredProvider }) {
            let preferred = ordered.remove(at: preferredIndex)
            ordered.insert(preferred, at: 0)
        }

        return ordered.enumerated().map { index, candidate in
            AIRouteDecision(
                provider: candidate.provider,
                model: candidate.model.id,
                reason: decisionReason(
                    for: candidate,
                    strategy: strategy,
                    request: request,
                    isFirst: index == 0
                ),
                isFallback: index > 0
            )
        }
    }

    private func decisionReason(
        for candidate: ProviderRouteCandidate,
        strategy: AIRoutingStrategy,
        request: AIRequest,
        isFirst: Bool
    ) -> String {
        if isFirst, request.preferredProvider == candidate.provider {
            return "Preferred provider selected."
        }

        switch strategy {
        case .balanced:
            return "Balanced strategy selected model with strong latency/cost tradeoff."
        case .lowestLatency:
            return "Lowest-latency strategy selected this route."
        case .lowestCost:
            return "Lowest-cost strategy selected this route."
        case .highestCapability:
            return "Highest-capability strategy selected this route."
        case .providerPriority:
            return "Provider-priority strategy selected this route."
        }
    }
}
