import Foundation

/// Adapter abstraction that isolates provider-specific transport and payload details.
public protocol AIProviderAdapter {
    var kind: AIProviderKind { get }
    var configuration: AIProviderConfiguration { get }

    func compatibleModels(for request: AIRequest, requiresStreaming: Bool) -> [AIModelDescriptor]
    func send(
        _ request: AIRequest,
        model: AIModelDescriptor,
        timeout: TimeInterval,
        session: URLSession
    ) async throws -> AIResponse
    func stream(
        _ request: AIRequest,
        model: AIModelDescriptor,
        timeout: TimeInterval,
        session: URLSession
    ) async throws -> AsyncThrowingStream<AIStreamChunk, Error>
}

public extension AIProviderAdapter {
    func compatibleModels(for request: AIRequest, requiresStreaming: Bool = false) -> [AIModelDescriptor] {
        var required = request.requiredCapabilities

        if request.expectsJSON {
            required.insert(.jsonOutput)
        }

        if requiresStreaming {
            required.insert(.streaming)
        }

        return configuration.supportedModels.filter { descriptor in
            required.isSubset(of: descriptor.capabilities)
        }
    }

    func stream(
        _ request: AIRequest,
        model: AIModelDescriptor,
        timeout: TimeInterval,
        session: URLSession
    ) async throws -> AsyncThrowingStream<AIStreamChunk, Error> {
        guard model.capabilities.contains(.streaming) else {
            throw AIRouterError.streamingNotSupported
        }

        let response = try await send(request, model: model, timeout: timeout, session: session)

        return AsyncThrowingStream { continuation in
            continuation.yield(
                AIStreamChunk(
                    delta: response.text,
                    provider: response.provider,
                    model: response.model,
                    isFinal: true
                )
            )
            continuation.finish()
        }
    }
}
