import XCTest
@testable import SwiftAIRouter

final class PreferredProviderSelectionTests: XCTestCase {
    func testPreferredProviderIsHonoredWhenCompatible() {
        let openAIModel = AIModelDescriptor(
            id: "openai-standard",
            capabilities: [.textGeneration],
            estimatedLatencyMs: 600,
            estimatedCostScore: 10
        )
        let googleModel = AIModelDescriptor(
            id: "google-fast",
            capabilities: [.textGeneration],
            estimatedLatencyMs: 120,
            estimatedCostScore: 20
        )

        let openAI = MockProviderAdapter(kind: .openAI, models: [openAIModel])
        let google = MockProviderAdapter(kind: .google, models: [googleModel])
        let registry = ProviderRegistry(adapters: [openAI, google])

        let request = AIRequest(
            prompt: "Prefer OpenAI",
            preferredProvider: .openAI,
            requiredCapabilities: [.textGeneration]
        )

        let decisions = RoutingEngine().routeDecisions(
            for: request,
            registry: registry,
            strategy: .lowestLatency
        )

        XCTAssertEqual(decisions.first?.provider, .openAI)
        XCTAssertEqual(decisions.first?.reason, "Preferred provider selected.")
    }
}
