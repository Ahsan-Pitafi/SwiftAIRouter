import Foundation

enum SSEParser {
    static func dataPayload(from line: String) -> String? {
        guard line.hasPrefix("data:") else {
            return nil
        }

        let payload = line.dropFirst("data:".count).trimmingCharacters(in: .whitespacesAndNewlines)
        return payload.isEmpty ? nil : payload
    }
}
