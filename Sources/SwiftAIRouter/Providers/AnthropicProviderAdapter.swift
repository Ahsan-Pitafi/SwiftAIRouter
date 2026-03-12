import Foundation

/// Anthropic adapter implementation using the Messages API.
public final class AnthropicProviderAdapter: AIProviderAdapter {
    public let kind: AIProviderKind = .anthropic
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
        let payload = AnthropicMessagesRequest(
            model: model.id,
            system: request.systemInstruction,
            maxTokens: request.maxTokens ?? 1024,
            temperature: request.temperature,
            stream: false,
            messages: [.init(role: "user", content: request.prompt)]
        )

        let encoded: Data
        do {
            encoded = try JSONEncoder().encode(payload)
        } catch {
            throw AIRouterError.requestEncodingFailed("Failed to encode Anthropic payload.")
        }

        let url = configuration.baseURL.appendingPathComponent("v1/messages")
        var headers = configuration.defaultHeaders
        headers["anthropic-version"] = headers["anthropic-version"] ?? "2023-06-01"

        let request = HTTPClient.makeJSONRequest(
            url: url,
            apiKeyHeader: ("x-api-key", configuration.apiKey),
            additionalHeaders: headers,
            timeout: timeout,
            body: encoded
        )

        let (data, _) = try await HTTPClient.data(for: request, session: session)

        let decoded: AnthropicMessagesResponse
        do {
            decoded = try JSONDecoder().decode(AnthropicMessagesResponse.self, from: data)
        } catch {
            throw AIRouterError.invalidResponse("Could not decode Anthropic response.")
        }

        let text = decoded.content.compactMap(\.text).joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !text.isEmpty else {
            throw AIRouterError.invalidResponse("Anthropic response had empty content.")
        }

        let promptTokens = decoded.usage?.inputTokens
        let completionTokens = decoded.usage?.outputTokens
        let totalTokens = [promptTokens, completionTokens].compactMap { $0 }.reduce(0, +)

        return AIResponse(
            provider: kind,
            model: decoded.model ?? model.id,
            text: text,
            latencyMs: 0,
            tokenUsage: decoded.usage == nil ? nil : AITokenUsage(
                promptTokens: promptTokens,
                completionTokens: completionTokens,
                totalTokens: totalTokens == 0 ? nil : totalTokens
            ),
            finishReason: decoded.stopReason,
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

        let payload = AnthropicMessagesRequest(
            model: model.id,
            system: request.systemInstruction,
            maxTokens: request.maxTokens ?? 1024,
            temperature: request.temperature,
            stream: true,
            messages: [.init(role: "user", content: request.prompt)]
        )

        let encoded: Data
        do {
            encoded = try JSONEncoder().encode(payload)
        } catch {
            throw AIRouterError.requestEncodingFailed("Failed to encode Anthropic streaming payload.")
        }

        let url = configuration.baseURL.appendingPathComponent("v1/messages")
        var headers = configuration.defaultHeaders
        headers["anthropic-version"] = headers["anthropic-version"] ?? "2023-06-01"

        let streamRequest = HTTPClient.makeJSONRequest(
            url: url,
            apiKeyHeader: ("x-api-key", configuration.apiKey),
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
                message: "Anthropic streaming request failed."
            )
        }

        return AsyncThrowingStream { continuation in
            Task {
                do {
                    for try await line in bytes.lines {
                        guard let payload = SSEParser.dataPayload(from: line) else {
                            continue
                        }

                        guard let data = payload.data(using: .utf8) else {
                            continue
                        }

                        let event = try JSONDecoder().decode(AnthropicStreamEvent.self, from: data)

                        if event.type == "content_block_delta", let delta = event.delta?.text, !delta.isEmpty {
                            continuation.yield(AIStreamChunk(delta: delta, provider: self.kind, model: model.id, isFinal: false))
                        }

                        if event.type == "message_stop" {
                            continuation.yield(AIStreamChunk(delta: "", provider: self.kind, model: model.id, isFinal: true))
                            continuation.finish()
                            return
                        }
                    }

                    continuation.yield(AIStreamChunk(delta: "", provider: self.kind, model: model.id, isFinal: true))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: AIRouterError.invalidResponse("Invalid Anthropic stream payload."))
                }
            }
        }
    }
}

private struct AnthropicMessagesRequest: Encodable {
    struct Message: Encodable {
        let role: String
        let content: String
    }

    let model: String
    let system: String?

    enum CodingKeys: String, CodingKey {
        case model
        case system
        case maxTokens = "max_tokens"
        case temperature
        case stream
        case messages
    }

    let maxTokens: Int
    let temperature: Double?
    let stream: Bool
    let messages: [Message]
}

private struct AnthropicMessagesResponse: Decodable {
    struct Content: Decodable {
        let type: String
        let text: String?
    }

    struct Usage: Decodable {
        enum CodingKeys: String, CodingKey {
            case inputTokens = "input_tokens"
            case outputTokens = "output_tokens"
        }

        let inputTokens: Int?
        let outputTokens: Int?
    }

    let model: String?
    let content: [Content]

    enum CodingKeys: String, CodingKey {
        case model
        case content
        case usage
        case stopReason = "stop_reason"
    }

    let usage: Usage?
    let stopReason: String?
}

private struct AnthropicStreamEvent: Decodable {
    struct Delta: Decodable {
        let text: String?
    }

    let type: String
    let delta: Delta?
}
