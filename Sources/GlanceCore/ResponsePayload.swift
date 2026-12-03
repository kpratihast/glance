import Foundation

/// Accept harmless presentation differences from local servers that do not enforce
/// response_format. Structure, completion, refusal and a separate hard size bound remain checked.
enum ResponsePayload {
    static func object(from content: String) -> [String: Any]? {
        guard content.utf8.count <= 131_072 else { return nil }
        var json = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if json.hasPrefix("```") {
            guard let newline = json.firstIndex(of: "\n"), json.hasSuffix("```") else { return nil }
            let language = json[json.index(json.startIndex, offsetBy: 3)..<newline].trimmingCharacters(in: .whitespaces).lowercased()
            guard language.isEmpty || language == "json" else { return nil }
            json = String(json[json.index(after: newline)..<json.index(json.endIndex, offsetBy: -3)])
        }
        guard let data = json.data(using: .utf8) else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }
    static func readableText(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= Config.maximumResponseCharacters else { return nil }
        return trimmed
    }
}
