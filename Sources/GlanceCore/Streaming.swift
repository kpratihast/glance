import Foundation

/// Collects Chat Completions SSE events without displaying JSON, reasoning, or protocol text.
public struct ChatCompletionStream {
    private var eventLines: [String] = []
    private var eventBytes = 0
    private var content = ""
    private var finishReason: String?
    private var usage: [String: Any] = [:]
    public private(set) var done = false
    public init() {}

    public mutating func consume(line: String) throws {
        guard !done else { return }
        if line.isEmpty {
            guard !eventLines.isEmpty else { return }
            let payload = eventLines.joined(separator: "\n")
            eventLines.removeAll(); eventBytes = 0
            if payload == "[DONE]" { done = true; return }
            guard let data = payload.data(using: .utf8),
                  let event = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  event["error"] == nil,
                  let choices = event["choices"] as? [[String: Any]], choices.count <= 1 else {
                throw InferenceError.invalidResponse
            }
            if let value = event["usage"] as? [String: Any] { usage = value }
            guard let choice = choices.first else { return }
            guard choice["index"] as? Int == 0, let delta = choice["delta"] as? [String: Any] else {
                throw InferenceError.invalidResponse
            }
            if let refusal = delta["refusal"] as? String, !refusal.isEmpty { throw InferenceError.refusal }
            if let text = delta["content"] as? String {
                guard finishReason == nil else { throw InferenceError.invalidResponse }
                content += text
                guard content.utf8.count <= 131_072 else { throw InferenceError.invalidResponse }
            }
            if let reason = choice["finish_reason"] as? String {
                guard reason == "stop" else { throw InferenceError.incomplete }
                finishReason = reason
            }
        } else if line.hasPrefix("data:") {
            var value = String(line.dropFirst(5))
            if value.first == " " { value.removeFirst() }
            eventBytes += value.utf8.count
            guard eventBytes <= 131_072 else { throw InferenceError.invalidResponse }
            eventLines.append(value)
        } // Ignore SSE comments (including MLX keepalives), IDs and event names.
    }

    public func preview(field: String, limit: Int) -> String? {
        PartialJSONString.value(field: field, in: content).map { String($0.prefix(limit)) }
    }

    public func completedResponse() throws -> Data {
        guard done, finishReason == "stop" else { throw InferenceError.incomplete }
        return try JSONSerialization.data(withJSONObject: [
            "choices": [["index": 0, "finish_reason": "stop", "message": ["role": "assistant", "content": content]]],
            "usage": usage
        ])
    }
}

/// Reads a string value from incomplete JSON. Unterminated escapes and surrogate pairs
/// stay hidden until complete; final responses still go through the strict contract parser.
private enum PartialJSONString {
    static func value(field: String, in text: String) -> String? {
        let chars = Array(text)
        var i = 0
        while i < chars.count {
            guard chars[i] == "\"" else { i += 1; continue }
            let start = i
            i += 1
            var escaped = false
            while i < chars.count {
                if !escaped && chars[i] == "\"" { break }
                if !escaped && chars[i] == "\\" { escaped = true } else { escaped = false }
                i += 1
            }
            guard i < chars.count else { return nil }
            let token = String(chars[start...i])
            i += 1
            guard (try? JSONDecoder().decode(String.self, from: Data(token.utf8))) == field else { continue }
            while i < chars.count && chars[i].isWhitespace { i += 1 }
            guard i < chars.count, chars[i] == ":" else { continue }
            i += 1
            while i < chars.count && chars[i].isWhitespace { i += 1 }
            guard i < chars.count, chars[i] == "\"" else { continue }
            let valueStart = i
            i += 1; escaped = false
            while i < chars.count {
                if !escaped && chars[i] == "\"" {
                    return try? JSONDecoder().decode(String.self, from: Data(String(chars[valueStart...i]).utf8))
                }
                if !escaped && chars[i] == "\\" { escaped = true } else { escaped = false }
                i += 1
            }
            // A JSON escape can end mid-token, including a UTF-16 surrogate pair.
            let raw = Array(chars[valueStart..<i])
            for trim in 0...min(12, raw.count - 1) {
                let candidate = String(raw.dropLast(trim)) + "\""
                if let value = try? JSONDecoder().decode(String.self, from: Data(candidate.utf8)) { return value }
            }
            return nil
        }
        return nil
    }
}
