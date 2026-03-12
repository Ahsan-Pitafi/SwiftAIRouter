import Foundation

/// Validates and normalizes incoming requests before routing.
public final class RequestBuilder {
    public init() {}

    public func prepare(_ request: AIRequest) throws -> AIRequest {
        let trimmedPrompt = request.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPrompt.isEmpty else {
            throw AIRouterError.requestEncodingFailed("Prompt cannot be empty.")
        }

        var prepared = request
        prepared.prompt = trimmedPrompt

        if prepared.expectsJSON {
            prepared.requiredCapabilities.insert(.jsonOutput)
        }

        return prepared
    }
}
