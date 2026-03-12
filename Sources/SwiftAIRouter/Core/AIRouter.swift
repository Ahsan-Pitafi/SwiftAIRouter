import Foundation

/// Public facade for sending and streaming AI requests across multiple providers.
public final class AIRouter {
    private let configuration: AIRouterConfiguration
    private let registry: ProviderRegistry
    private let requestBuilder: RequestBuilder
    private let responseMapper: ResponseMapper
    private let failureClassifier: FailureClassifier
    private let routingEngine: RoutingEngine
    private let session: URLSession

    public init(
        configuration: AIRouterConfiguration,
        registry: ProviderRegistry? = nil,
        requestBuilder: RequestBuilder = RequestBuilder(),
        responseMapper: ResponseMapper = ResponseMapper(),
        failureClassifier: FailureClassifier = FailureClassifier(),
        routingEngine: RoutingEngine = RoutingEngine(),
        session: URLSession = .shared
    ) {
        self.configuration = configuration
        self.registry = registry ?? ProviderRegistry(configurations: configuration.registeredProviders)
        self.requestBuilder = requestBuilder
        self.responseMapper = responseMapper
        self.failureClassifier = failureClassifier
        self.routingEngine = routingEngine
        self.session = session
    }

    /// Sends a one-shot request and returns a unified response.
    public func send(request: AIRequest) async throws -> AIResponse {
        let preparedRequest = try requestBuilder.prepare(request)

        let routeDecisions = routingEngine.routeDecisions(
            for: preparedRequest,
            registry: registry,
            strategy: configuration.defaultRoutingStrategy,
            requiresStreaming: false
        )

        guard !routeDecisions.isEmpty else {
            throw AIRouterError.noCompatibleProvider
        }

        var lastError: AIRouterError?

        for decision in routeDecisions {
            guard let adapter = registry.adapter(for: decision.provider) else {
                lastError = AIRouterError.providerNotConfigured(decision.provider)
                continue
            }

            guard let model = modelDescriptor(id: decision.model, for: adapter) else {
                lastError = AIRouterError.noCompatibleProvider
                continue
            }

            let startedAt = Date()
            log("Attempting send on \(decision.provider.rawValue) using model \(decision.model)")

            do {
                let response = try await sendWithRetry(adapter: adapter, request: preparedRequest, model: model)
                let latencyMs = Int(Date().timeIntervalSince(startedAt) * 1000)
                return responseMapper.map(response, routeDecision: decision, latencyMs: max(0, latencyMs))
            } catch {
                let normalized = normalize(error)
                lastError = normalized

                let classification = failureClassifier.classify(normalized)
                if !classification.shouldFallback {
                    throw normalized
                }

                log("Fallback triggered after \(decision.provider.rawValue) failed: \(String(describing: normalized))")
            }
        }

        throw AIRouterError.fallbackExhausted(lastError: lastErrorDescription(lastError))
    }

    /// Sends a streaming request and returns an async stream of chunks.
    public func stream(request: AIRequest) async throws -> AsyncThrowingStream<AIStreamChunk, Error> {
        var preparedRequest = try requestBuilder.prepare(request)
        preparedRequest.requiredCapabilities.insert(.streaming)

        let routeDecisions = routingEngine.routeDecisions(
            for: preparedRequest,
            registry: registry,
            strategy: configuration.defaultRoutingStrategy,
            requiresStreaming: true
        )

        guard !routeDecisions.isEmpty else {
            throw AIRouterError.streamingNotSupported
        }

        var lastError: AIRouterError?

        for decision in routeDecisions {
            guard let adapter = registry.adapter(for: decision.provider) else {
                lastError = AIRouterError.providerNotConfigured(decision.provider)
                continue
            }

            guard let model = modelDescriptor(id: decision.model, for: adapter) else {
                lastError = AIRouterError.noCompatibleProvider
                continue
            }

            do {
                return try await streamWithRetry(adapter: adapter, request: preparedRequest, model: model)
            } catch {
                let normalized = normalize(error)
                lastError = normalized

                let classification = failureClassifier.classify(normalized)
                if !classification.shouldFallback {
                    throw normalized
                }

                log("Streaming fallback triggered after \(decision.provider.rawValue) failed: \(String(describing: normalized))")
            }
        }

        throw AIRouterError.fallbackExhausted(lastError: lastErrorDescription(lastError))
    }

    private func sendWithRetry(
        adapter: any AIProviderAdapter,
        request: AIRequest,
        model: AIModelDescriptor
    ) async throws -> AIResponse {
        var attempt = 0

        while true {
            do {
                return try await adapter.send(
                    request,
                    model: model,
                    timeout: configuration.timeout,
                    session: session
                )
            } catch {
                let normalized = normalize(error)
                let classification = failureClassifier.classify(normalized)

                guard classification.isRetryable,
                      attempt < configuration.retryPolicy.maxRetriesPerProvider else {
                    throw normalized
                }

                attempt += 1
                let backoffMs = configuration.retryPolicy.baseDelayMs * UInt64(attempt)
                log("Retrying \(adapter.kind.rawValue) request (attempt \(attempt))")
                try await Task.sleep(nanoseconds: backoffMs * 1_000_000)
            }
        }
    }

    private func streamWithRetry(
        adapter: any AIProviderAdapter,
        request: AIRequest,
        model: AIModelDescriptor
    ) async throws -> AsyncThrowingStream<AIStreamChunk, Error> {
        var attempt = 0

        while true {
            do {
                return try await adapter.stream(
                    request,
                    model: model,
                    timeout: configuration.timeout,
                    session: session
                )
            } catch {
                let normalized = normalize(error)
                let classification = failureClassifier.classify(normalized)

                guard classification.isRetryable,
                      attempt < configuration.retryPolicy.maxRetriesPerProvider else {
                    throw normalized
                }

                attempt += 1
                let backoffMs = configuration.retryPolicy.baseDelayMs * UInt64(attempt)
                log("Retrying streaming request on \(adapter.kind.rawValue) (attempt \(attempt))")
                try await Task.sleep(nanoseconds: backoffMs * 1_000_000)
            }
        }
    }

    private func modelDescriptor(id: String, for adapter: any AIProviderAdapter) -> AIModelDescriptor? {
        adapter.configuration.supportedModels.first(where: { $0.id == id })
    }

    private func normalize(_ error: Error) -> AIRouterError {
        if let routerError = error as? AIRouterError {
            return routerError
        }

        if let urlError = error as? URLError {
            return AIRouterError.networkFailure(urlError.localizedDescription)
        }

        return AIRouterError.networkFailure(error.localizedDescription)
    }

    private func lastErrorDescription(_ error: AIRouterError?) -> String {
        guard let error else {
            return "All providers failed for unknown reasons."
        }

        return String(describing: error)
    }

    private func log(_ message: String) {
        guard configuration.isLoggingEnabled else {
            return
        }

        print("[SwiftAIRouter] \(message)")
    }
}
