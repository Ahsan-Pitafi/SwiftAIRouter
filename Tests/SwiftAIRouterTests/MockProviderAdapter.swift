import Foundation
@testable import SwiftAIRouter

final class MockProviderAdapter: AIProviderAdapter {
    let kind: AIProviderKind
    let configuration: AIProviderConfiguration

    var sendHandler: ((AIRequest, AIModelDescriptor) async throws -> AIResponse)?
    var streamHandler: ((AIRequest, AIModelDescriptor) async throws -> AsyncThrowingStream<AIStreamChunk, Error>)?

    init(
        kind: AIProviderKind,
        models: [AIModelDescriptor],
        sendHandler: ((AIRequest, AIModelDescriptor) async throws -> AIResponse)? = nil,
        streamHandler: ((AIRequest, AIModelDescriptor) async throws -> AsyncThrowingStream<AIStreamChunk, Error>)? = nil
    ) {
        self.kind = kind
        self.configuration = AIProviderConfiguration(
            provider: kind,
            apiKey: "test-key",
            baseURL: URL(string: "https://example.com")!,
            supportedModels: models
        )
        self.sendHandler = sendHandler
        self.streamHandler = streamHandler
    }

    func send(
        _ request: AIRequest,
        model: AIModelDescriptor,
        timeout: TimeInterval,
        session: URLSession
    ) async throws -> AIResponse {
        if let sendHandler {
            return try await sendHandler(request, model)
        }

        return AIResponse(
            provider: kind,
            model: model.id,
            text: "ok",
            latencyMs: 0,
            tokenUsage: nil,
            finishReason: "stop",
            rawPayload: nil
        )
    }

    func stream(
        _ request: AIRequest,
        model: AIModelDescriptor,
        timeout: TimeInterval,
        session: URLSession
    ) async throws -> AsyncThrowingStream<AIStreamChunk, Error> {
        if let streamHandler {
            return try await streamHandler(request, model)
        }

        return AsyncThrowingStream { continuation in
            continuation.yield(AIStreamChunk(delta: "ok", provider: kind, model: model.id, isFinal: false))
            continuation.yield(AIStreamChunk(delta: "", provider: kind, model: model.id, isFinal: true))
            continuation.finish()
        }
    }
}
