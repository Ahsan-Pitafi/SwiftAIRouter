import XCTest
@testable import SwiftAIRouter

final class FallbackBehaviorTests: XCTestCase {
    func testRouterFallsBackToNextCompatibleProvider() async throws {
        let model = AIModelDescriptor(
            id: "general",
            capabilities: [.textGeneration],
            estimatedLatencyMs: 250,
            estimatedCostScore: 25
        )

        let openAI = MockProviderAdapter(
            kind: .openAI,
            models: [model],
            sendHandler: { _, _ in
                throw AIRouterError.networkFailure("temporary outage")
            }
        )

        let anthropic = MockProviderAdapter(
            kind: .anthropic,
            models: [model],
            sendHandler: { _, model in
                AIResponse(
                    provider: .anthropic,
                    model: model.id,
                    text: "fallback success",
                    latencyMs: 0,
                    tokenUsage: nil,
                    finishReason: "stop",
                    rawPayload: nil
                )
            }
        )

        let registry = ProviderRegistry(adapters: [openAI, anthropic])

        let config = AIRouterConfiguration(
            registeredProviders: [],
            defaultRoutingStrategy: .providerPriority([.openAI, .anthropic]),
            timeout: 15,
            retryPolicy: AIRetryPolicy(maxRetriesPerProvider: 0, baseDelayMs: 1),
            isLoggingEnabled: false
        )

        let router = AIRouter(configuration: config, registry: registry)

        let response = try await router.send(request: AIRequest(prompt: "Route with fallback"))
        XCTAssertEqual(response.provider, .anthropic)
        XCTAssertEqual(response.text, "fallback success")
    }
}
