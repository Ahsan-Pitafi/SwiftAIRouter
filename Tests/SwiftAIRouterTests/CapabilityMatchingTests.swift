import XCTest
@testable import SwiftAIRouter

final class CapabilityMatchingTests: XCTestCase {
    func testJSONCapabilityFiltersIncompatibleModels() {
        let plainModel = AIModelDescriptor(
            id: "plain",
            capabilities: [.textGeneration],
            estimatedLatencyMs: 220,
            estimatedCostScore: 15
        )
        let jsonModel = AIModelDescriptor(
            id: "json",
            capabilities: [.textGeneration, .jsonOutput],
            estimatedLatencyMs: 260,
            estimatedCostScore: 18
        )

        let openAI = MockProviderAdapter(kind: .openAI, models: [plainModel])
        let anthropic = MockProviderAdapter(kind: .anthropic, models: [jsonModel])
        let registry = ProviderRegistry(adapters: [openAI, anthropic])

        let engine = RoutingEngine()
        let request = AIRequest(
            prompt: "Return JSON only",
            requiredCapabilities: [.textGeneration],
            expectsJSON: true
        )

        let decisions = engine.routeDecisions(
            for: request,
            registry: registry,
            strategy: .balanced
        )

        XCTAssertEqual(decisions.count, 1)
        XCTAssertEqual(decisions.first?.provider, .anthropic)
        XCTAssertEqual(decisions.first?.model, "json")
    }
}
