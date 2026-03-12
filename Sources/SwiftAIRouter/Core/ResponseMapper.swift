import Foundation

/// Normalizes provider responses into the public unified response shape.
public final class ResponseMapper {
    public init() {}

    public func map(_ response: AIResponse, routeDecision: AIRouteDecision, latencyMs: Int) -> AIResponse {
        AIResponse(
            provider: routeDecision.provider,
            model: routeDecision.model,
            text: response.text,
            latencyMs: latencyMs,
            tokenUsage: response.tokenUsage,
            finishReason: response.finishReason,
            rawPayload: response.rawPayload
        )
    }
}
