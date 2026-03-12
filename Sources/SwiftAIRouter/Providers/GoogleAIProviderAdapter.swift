import Foundation

/// Google adapter implementation for Gemini models.
public final class GoogleAIProviderAdapter: AIProviderAdapter {
    public let kind: AIProviderKind = .google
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
        let payload = GoogleGenerateContentRequest(
            contents: [.init(parts: [.init(text: request.prompt)])],
            systemInstruction: request.systemInstruction.map { .init(parts: [.init(text: $0)]) },
            generationConfig: .init(
                temperature: request.temperature,
                maxOutputTokens: request.maxTokens,
                responseMimeType: request.expectsJSON ? "application/json" : nil
            )
        )

        let encoded: Data
        do {
            encoded = try JSONEncoder().encode(payload)
        } catch {
            throw AIRouterError.requestEncodingFailed("Failed to encode Google payload.")
        }

        var components = URLComponents(url: configuration.baseURL.appendingPathComponent("v1beta/models/\(model.id):generateContent"), resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(name: "key", value: configuration.apiKey)]

        guard let url = components?.url else {
            throw AIRouterError.requestEncodingFailed("Failed to build Google request URL.")
        }

        let request = HTTPClient.makeJSONRequest(
            url: url,
            additionalHeaders: configuration.defaultHeaders,
            timeout: timeout,
            body: encoded
        )

        let (data, _) = try await HTTPClient.data(for: request, session: session)

        let decoded: GoogleGenerateContentResponse
        do {
            decoded = try JSONDecoder().decode(GoogleGenerateContentResponse.self, from: data)
        } catch {
            throw AIRouterError.invalidResponse("Could not decode Google response.")
        }

        guard let candidate = decoded.candidates.first else {
            throw AIRouterError.invalidResponse("Google response had no candidates.")
        }

        let text = candidate.content?.parts?.compactMap(\.text).joined()
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        guard !text.isEmpty else {
            throw AIRouterError.invalidResponse("Google response had empty content.")
        }

        return AIResponse(
            provider: kind,
            model: model.id,
            text: text,
            latencyMs: 0,
            tokenUsage: decoded.usageMetadata.map {
                AITokenUsage(
                    promptTokens: $0.promptTokenCount,
                    completionTokens: $0.candidatesTokenCount,
                    totalTokens: $0.totalTokenCount
                )
            },
            finishReason: candidate.finishReason,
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

        let payload = GoogleGenerateContentRequest(
            contents: [.init(parts: [.init(text: request.prompt)])],
            systemInstruction: request.systemInstruction.map { .init(parts: [.init(text: $0)]) },
            generationConfig: .init(
                temperature: request.temperature,
                maxOutputTokens: request.maxTokens,
                responseMimeType: request.expectsJSON ? "application/json" : nil
            )
        )

        let encoded: Data
        do {
            encoded = try JSONEncoder().encode(payload)
        } catch {
            throw AIRouterError.requestEncodingFailed("Failed to encode Google streaming payload.")
        }

        var components = URLComponents(url: configuration.baseURL.appendingPathComponent("v1beta/models/\(model.id):streamGenerateContent"), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "key", value: configuration.apiKey),
            URLQueryItem(name: "alt", value: "sse")
        ]

        guard let url = components?.url else {
            throw AIRouterError.requestEncodingFailed("Failed to build Google stream URL.")
        }

        let streamRequest = HTTPClient.makeJSONRequest(
            url: url,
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
                message: "Google streaming request failed."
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

                        let event = try JSONDecoder().decode(GoogleGenerateContentResponse.self, from: data)
                        guard let candidate = event.candidates.first else {
                            continue
                        }

                        let delta = candidate.content?.parts?.compactMap(\.text).joined() ?? ""
                        if !delta.isEmpty {
                            continuation.yield(AIStreamChunk(delta: delta, provider: self.kind, model: model.id, isFinal: false))
                        }

                        if candidate.finishReason != nil {
                            continuation.yield(AIStreamChunk(delta: "", provider: self.kind, model: model.id, isFinal: true))
                            continuation.finish()
                            return
                        }
                    }

                    continuation.yield(AIStreamChunk(delta: "", provider: self.kind, model: model.id, isFinal: true))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: AIRouterError.invalidResponse("Invalid Google stream payload."))
                }
            }
        }
    }
}

private struct GoogleGenerateContentRequest: Encodable {
    struct Content: Encodable {
        struct Part: Encodable {
            let text: String
        }

        let parts: [Part]
    }

    struct GenerationConfig: Encodable {
        let temperature: Double?

        enum CodingKeys: String, CodingKey {
            case temperature
            case maxOutputTokens = "maxOutputTokens"
            case responseMimeType = "responseMimeType"
        }

        let maxOutputTokens: Int?
        let responseMimeType: String?
    }

    let contents: [Content]

    enum CodingKeys: String, CodingKey {
        case contents
        case systemInstruction = "system_instruction"
        case generationConfig = "generation_config"
    }

    let systemInstruction: Content?
    let generationConfig: GenerationConfig
}

private struct GoogleGenerateContentResponse: Decodable {
    struct Candidate: Decodable {
        struct Content: Decodable {
            struct Part: Decodable {
                let text: String?
            }

            let parts: [Part]?
        }

        let content: Content?

        enum CodingKeys: String, CodingKey {
            case content
            case finishReason = "finishReason"
        }

        let finishReason: String?
    }

    struct UsageMetadata: Decodable {
        let promptTokenCount: Int?
        let candidatesTokenCount: Int?
        let totalTokenCount: Int?
    }

    let candidates: [Candidate]
    let usageMetadata: UsageMetadata?
}
