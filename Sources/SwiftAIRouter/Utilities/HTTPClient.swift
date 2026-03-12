import Foundation

enum HTTPClient {
    static func makeJSONRequest(
        url: URL,
        apiKeyHeader: (name: String, value: String)? = nil,
        additionalHeaders: [String: String],
        timeout: TimeInterval,
        body: Data
    ) -> URLRequest {
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        if let apiKeyHeader {
            request.setValue(apiKeyHeader.value, forHTTPHeaderField: apiKeyHeader.name)
        }

        for (header, value) in additionalHeaders {
            request.setValue(value, forHTTPHeaderField: header)
        }

        return request
    }

    static func data(for request: URLRequest, session: URLSession) async throws -> (Data, HTTPURLResponse) {
        do {
            let (data, response) = try await session.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw AIRouterError.invalidResponse("Expected HTTP response.")
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                let message = String(data: data, encoding: .utf8) ?? "Provider returned status code \(httpResponse.statusCode)."
                throw AIRouterError.providerRejectedRequest(statusCode: httpResponse.statusCode, message: message)
            }

            return (data, httpResponse)
        } catch let error as AIRouterError {
            throw error
        } catch let error as URLError {
            throw AIRouterError.networkFailure(error.localizedDescription)
        } catch {
            throw AIRouterError.networkFailure(error.localizedDescription)
        }
    }
}
