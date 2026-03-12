import XCTest
@testable import SwiftAIRouter

final class RoutingEngineTests: XCTestCase {
    func testLowestLatencyRouteSelection() {
        let slowModel = AIModelDescriptor(
            id: "slow-model",
            capabilities: [.textGeneration],
            estimatedLatencyMs: 700,
            estimatedCostScore: 20
        )
        let fastModel = AIModelDescriptor(
            id: "fast-model",
            capabilities: [.textGeneration],
            estimatedLatencyMs: 180,
            estimatedCostScore: 40
        )

        let openAI = MockProviderAdapter(kind: .openAI, models: [slowModel])
        let google = MockProviderAdapter(kind: .google, models: [fastModel])
        let registry = ProviderRegistry(adapters: [openAI, google])

        let engine = RoutingEngine()
        let request = AIRequest(prompt: "Explain async/await", requiredCapabilities: [.textGeneration])

        let decisions = engine.routeDecisions(
            for: request,
            registry: registry,
            strategy: .lowestLatency
        )

        XCTAssertEqual(decisions.first?.provider, .google)
        XCTAssertEqual(decisions.first?.model, "fast-model")
        XCTAssertEqual(decisions.dropFirst().first?.isFallback, true)
    }
}
