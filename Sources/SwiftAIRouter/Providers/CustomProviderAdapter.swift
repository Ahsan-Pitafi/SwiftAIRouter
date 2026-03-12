import Foundation

/// Generic adapter for custom vendor endpoints.
public final class CustomProviderAdapter: AIProviderAdapter {
    public let kind: AIProviderKind = .custom
    public let configuration: AIProviderConfiguration

    public init(configuration: AIProviderConfiguration) {
        self.configuration = configuration
    }

    public func send(
        _ request: AIRequest,
        model: AIModelDescriptor,
        timeout: TimeInterval,
        session: URLSession
    ) async throws -> AIResponse {
        let payload = CustomProviderRequest(
            model: model.id,
            prompt: request.prompt,
            systemInstruction: request.systemInstruction,
            temperature: request.temperature,
            maxTokens: request.maxTokens,
            expectsJSON: request.expectsJSON,
            metadata: request.metadata
        )

        let encoded: Data
        do {
            encoded = try JSONEncoder().encode(payload)
        } catch {
            throw AIRouterError.requestEncodingFailed("Failed to encode custom provider payload.")
        }

        var headers = configuration.defaultHeaders
        if !configuration.apiKey.isEmpty {
            headers["Authorization"] = "Bearer \(configuration.apiKey)"
        }

        let request = HTTPClient.makeJSONRequest(
            url: configuration.baseURL,
            additionalHeaders: headers,
            timeout: timeout,
            body: encoded
        )

        let (data, _) = try await HTTPClient.data(for: request, session: session)

        let decoded: CustomProviderResponse
        do {
            decoded = try JSONDecoder().decode(CustomProviderResponse.self, from: data)
        } catch {
            throw AIRouterError.invalidResponse("Could not decode custom provider response.")
        }

        return AIResponse(
            provider: kind,
            model: decoded.model ?? model.id,
            text: decoded.text,
            latencyMs: 0,
            tokenUsage: decoded.tokenUsage.map {
                AITokenUsage(
                    promptTokens: $0.promptTokens,
                    completionTokens: $0.completionTokens,
                    totalTokens: $0.totalTokens
                )
            },
            finishReason: decoded.finishReason,
            rawPayload: data
        )
    }

    public func stream(
        _ request: AIRequest,
        model: AIModelDescriptor,
        timeout: TimeInterval,
        session: URLSession
    ) async throws -> AsyncThrowingStream<AIStreamChunk, Error> {
        guard model.capabilities.contains(.streaming) else {
            throw AIRouterError.streamingNotSupported
        }

        let payload = CustomProviderRequest(
            model: model.id,
            prompt: request.prompt,
            systemInstruction: request.systemInstruction,
            temperature: request.temperature,
            maxTokens: request.maxTokens,
            expectsJSON: request.expectsJSON,
            metadata: request.metadata
        )

        let encoded: Data
        do {
            encoded = try JSONEncoder().encode(payload)
        } catch {
            throw AIRouterError.requestEncodingFailed("Failed to encode custom provider streaming payload.")
        }

        var headers = configuration.defaultHeaders
        headers["Accept"] = "text/event-stream"
        if !configuration.apiKey.isEmpty {
            headers["Authorization"] = "Bearer \(configuration.apiKey)"
        }

        let streamRequest = HTTPClient.makeJSONRequest(
            url: configuration.baseURL,
            additionalHeaders: headers,
            timeout: timeout,
            body: encoded
        )

        let (bytes, response): (URLSession.AsyncBytes, URLResponse)
        do {
            (bytes, response) = try await session.bytes(for: streamRequest)
        } catch let error as URLError {
            throw AIRouterError.networkFailure(error.localizedDescription)
        } catch {
            throw AIRouterError.networkFailure(error.localizedDescription)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw AIRouterError.invalidResponse("Expected HTTP response.")
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw AIRouterError.providerRejectedRequest(
                statusCode: httpResponse.statusCode,
                message: "Custom provider streaming request failed."
            )
        }

        return AsyncThrowingStream { continuation in
            Task {
                do {
                    for try await line in bytes.lines {
                        guard let payload = SSEParser.dataPayload(from: line), let data = payload.data(using: .utf8) else {
                            continue
                        }

                        let event = try JSONDecoder().decode(CustomProviderStreamEvent.self, from: data)
                        continuation.yield(AIStreamChunk(
                            delta: event.delta,
                            provider: self.kind,
                            model: model.id,
                            isFinal: event.isFinal
                        ))

                        if event.isFinal {
                            continuation.finish()
                            return
                        }
                    }

                    continuation.finish()
                } catch {
                    continuation.finish(throwing: AIRouterError.invalidResponse("Invalid custom stream payload."))
                }
            }
        }
    }
}

private struct CustomProviderRequest: Encodable {
    let model: String
    let prompt: String
    let systemInstruction: String?
    let temperature: Double?
    let maxTokens: Int?
    let expectsJSON: Bool
    let metadata: [String: String]
}

private struct CustomProviderResponse: Decodable {
    struct TokenUsage: Decodable {
        let promptTokens: Int?
        let completionTokens: Int?
        let totalTokens: Int?
    }

    let model: String?
    let text: String
    let finishReason: String?
    let tokenUsage: TokenUsage?
}

private struct CustomProviderStreamEvent: Decodable {
    let delta: String
    let isFinal: Bool
}
