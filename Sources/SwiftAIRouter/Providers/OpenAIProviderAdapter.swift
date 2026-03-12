import Foundation

/// OpenAI adapter implementation using chat completions.
public final class OpenAIProviderAdapter: AIProviderAdapter {
    public let kind: AIProviderKind = .openAI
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
        let payload = try buildPayload(for: request, model: model.id, streaming: false)
        let encoded = try encode(payload)

        let url = configuration.baseURL.appendingPathComponent("v1/chat/completions")
        let request = HTTPClient.makeJSONRequest(
            url: url,
            apiKeyHeader: ("Authorization", "Bearer \(configuration.apiKey)"),
            additionalHeaders: configuration.defaultHeaders,
            timeout: timeout,
            body: encoded
        )

        let (data, _) = try await HTTPClient.data(for: request, session: session)

        let decoded: OpenAIChatResponse
        do {
            decoded = try JSONDecoder().decode(OpenAIChatResponse.self, from: data)
        } catch {
            throw AIRouterError.invalidResponse("Could not decode OpenAI response.")
        }

        guard let choice = decoded.choices.first else {
            throw AIRouterError.invalidResponse("OpenAI returned no choices.")
        }

        let text = choice.message.content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            throw AIRouterError.invalidResponse("OpenAI response had empty content.")
        }

        let usage = AITokenUsage(
            promptTokens: decoded.usage?.promptTokens,
            completionTokens: decoded.usage?.completionTokens,
            totalTokens: decoded.usage?.totalTokens
        )

        return AIResponse(
            provider: kind,
            model: decoded.model ?? model.id,
            text: text,
            latencyMs: 0,
            tokenUsage: decoded.usage == nil ? nil : usage,
            finishReason: choice.finishReason,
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

        let payload = try buildPayload(for: request, model: model.id, streaming: true)
        let encoded = try encode(payload)

        let url = configuration.baseURL.appendingPathComponent("v1/chat/completions")
        let streamRequest = HTTPClient.makeJSONRequest(
            url: url,
            apiKeyHeader: ("Authorization", "Bearer \(configuration.apiKey)"),
            additionalHeaders: configuration.defaultHeaders,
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
                message: "OpenAI streaming request failed."
            )
        }

        return AsyncThrowingStream { continuation in
            Task {
                do {
                    for try await line in bytes.lines {
                        guard let payload = SSEParser.dataPayload(from: line) else {
                            continue
                        }

                        if payload == "[DONE]" {
                            continuation.yield(AIStreamChunk(delta: "", provider: self.kind, model: model.id, isFinal: true))
                            continuation.finish()
                            return
                        }

                        guard let eventData = payload.data(using: .utf8) else {
                            continue
                        }

                        let event = try JSONDecoder().decode(OpenAIStreamResponse.self, from: eventData)
                        guard let choice = event.choices.first else {
                            continue
                        }

                        if let delta = choice.delta.content, !delta.isEmpty {
                            continuation.yield(
                                AIStreamChunk(
                                    delta: delta,
                                    provider: self.kind,
                                    model: model.id,
                                    isFinal: false
                                )
                            )
                        }

                        if choice.finishReason != nil {
                            continuation.yield(AIStreamChunk(delta: "", provider: self.kind, model: model.id, isFinal: true))
                            continuation.finish()
                            return
                        }
                    }

                    continuation.yield(AIStreamChunk(delta: "", provider: self.kind, model: model.id, isFinal: true))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: AIRouterError.invalidResponse("Invalid OpenAI stream payload."))
                }
            }
        }
    }

    private func buildPayload(for request: AIRequest, model: String, streaming: Bool) throws -> OpenAIChatRequest {
        var messages: [OpenAIChatRequest.Message] = []

        if let systemInstruction = request.systemInstruction, !systemInstruction.isEmpty {
            messages.append(.init(role: "system", content: systemInstruction))
        }

        messages.append(.init(role: "user", content: request.prompt))

        return OpenAIChatRequest(
            model: model,
            messages: messages,
            temperature: request.temperature,
            maxTokens: request.maxTokens,
            stream: streaming,
            responseFormat: request.expectsJSON ? .init(type: "json_object") : nil
        )
    }

    private func encode(_ payload: OpenAIChatRequest) throws -> Data {
        do {
            return try JSONEncoder().encode(payload)
        } catch {
            throw AIRouterError.requestEncodingFailed("Failed to encode OpenAI payload.")
        }
    }
}

private struct OpenAIChatRequest: Encodable {
    struct Message: Encodable {
        let role: String
        let content: String
    }

    struct ResponseFormat: Encodable {
        let type: String
    }

    let model: String
    let messages: [Message]
    let temperature: Double?

    enum CodingKeys: String, CodingKey {
        case model
        case messages
        case temperature
        case maxTokens = "max_tokens"
        case stream
        case responseFormat = "response_format"
    }

    let maxTokens: Int?
    let stream: Bool
    let responseFormat: ResponseFormat?
}

private struct OpenAIChatResponse: Decodable {
    struct Choice: Decodable {
        struct Message: Decodable {
            let content: String
        }

        let message: Message

        enum CodingKeys: String, CodingKey {
            case message
            case finishReason = "finish_reason"
        }

        let finishReason: String?
    }

    struct Usage: Decodable {
        enum CodingKeys: String, CodingKey {
            case promptTokens = "prompt_tokens"
            case completionTokens = "completion_tokens"
            case totalTokens = "total_tokens"
        }

        let promptTokens: Int?
        let completionTokens: Int?
        let totalTokens: Int?
    }

    let choices: [Choice]
    let model: String?
    let usage: Usage?
}

private struct OpenAIStreamResponse: Decodable {
    struct Choice: Decodable {
        struct Delta: Decodable {
            let content: String?
        }

        let delta: Delta

        enum CodingKeys: String, CodingKey {
            case delta
            case finishReason = "finish_reason"
        }

        let finishReason: String?
    }

    let choices: [Choice]
}
