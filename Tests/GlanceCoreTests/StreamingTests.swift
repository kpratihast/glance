import Foundation
import GlanceCore

final class StreamingTests: CheckSuite {
    func event(_ stream: inout ChatCompletionStream, content: String? = nil, finish: String? = nil,
               extra: [String: Any] = [:]) throws {
        var delta = extra
        if let content { delta["content"] = content }
        var choice: [String: Any] = ["index": 0, "delta": delta]
        if let finish { choice["finish_reason"] = finish }
        let data = try JSONSerialization.data(withJSONObject: ["choices": [choice]])
        try stream.consume(line: "data: " + String(decoding: data, as: UTF8.self))
        try stream.consume(line: "")
    }
    func finish(_ stream: inout ChatCompletionStream) throws {
        try event(&stream, finish: "stop")
        try stream.consume(line: "data: [DONE]")
        try stream.consume(line: "")
    }
    func testFragmentsExposeOnlyDecodedAnswerAndTrackUsage() throws {
        var stream = ChatCompletionStream()
        try stream.consume(line: ": keepalive 10/100"); try stream.consume(line: "")
        try event(&stream, extra: ["reasoning_content": "private reasoning"])
        expectNil(stream.preview(field: "text", limit: 180))
        try event(&stream, content: #"{"insights":[{"type":"NEXT","text":"Check"#)
        expectEqual(stream.preview(field: "text", limit: 180), "Check")
        expectThrows(try stream.completedResponse())
        try event(&stream, content: #" port 3000."}]}"#)
        expectEqual(stream.preview(field: "text", limit: 180), "Check port 3000.")
        try event(&stream, finish: "stop")
        try stream.consume(line: #"data: {"choices":[],"usage":{"prompt_tokens":10,"completion_tokens":8}}"#)
        try stream.consume(line: "")
        try stream.consume(line: "data: [DONE]"); try stream.consume(line: "")
        let result = try VLLMContract.parse(stream.completedResponse())
        expectEqual(result.insight?.text, "Check port 3000.")
        expectEqual(result.inputTokens, 10); expectEqual(result.outputTokens, 8)
    }
    func testPartialEscapesAndUnicodeNeverLeakJSON() throws {
        var stream = ChatCompletionStream()
        try event(&stream, content: #"{"answer":"Run \"#)
        expectEqual(stream.preview(field: "answer", limit: 500), "Run ")
        try event(&stream, content: #""lsof\"\nThen \uD83D"#)
        expectEqual(stream.preview(field: "answer", limit: 500), "Run \"lsof\"\nThen ")
        try event(&stream, content: #"\uDE00 café"}"#)
        expectEqual(stream.preview(field: "answer", limit: 500), "Run \"lsof\"\nThen 😀 café")
        try finish(&stream)
        let answer = try FollowUpContract.parse(stream.completedResponse(), detail: .medium)
        expectEqual(answer, "Run \"lsof\"\nThen 😀 café")
    }
    func testTruncationRefusalAndMalformedStreamsFailClosed() throws {
        var unfinished = ChatCompletionStream()
        try event(&unfinished, content: #"{"answer":"Partial"#)
        expectThrows(try unfinished.completedResponse())
        expectThrows(try event(&unfinished, finish: "length"))
        var refused = ChatCompletionStream()
        expectThrows(try event(&refused, extra: ["refusal": "declined"]))
        var invalid = ChatCompletionStream()
        try invalid.consume(line: "data: broken JSON")
        expectThrows(try invalid.consume(line: ""))
        var wrongShape = ChatCompletionStream()
        try event(&wrongShape, content: #"{"answer":"Looks okay","extra":true}"#)
        try finish(&wrongShape)
        expectThrows(try FollowUpContract.parse(wrongShape.completedResponse(), detail: .medium))
    }
    func testReadablePreviewSurvivesFinalFormattingAndLength() throws {
        let text = "Current answer, not the previous response.\n" + Array(repeating: "detail", count: 65).joined(separator: " ")
        let payload = String(decoding: try JSONSerialization.data(withJSONObject: ["insights": [["type": "explain", "text": text]]]), as: UTF8.self)
        var stream = ChatCompletionStream()
        try event(&stream, content: "```json\n" + payload + "\n```")
        let preview = stream.preview(field: "text", limit: Config.maximumResponseCharacters)
        expectEqual(preview, text)
        try finish(&stream)
        let result = try VLLMContract.parse(stream.completedResponse(), detail: .direct)
        expectEqual(result.insight?.text, preview)
    }
    func testPreviewLimitsAndEmptyInsights() throws {
        var stream = ChatCompletionStream()
        try event(&stream, content: #"{"answer":"abcdef"}"#)
        expectEqual(stream.preview(field: "answer", limit: 3), "abc")
        var empty = ChatCompletionStream()
        try event(&empty, content: #"{"insights":[]}"#)
        expectNil(empty.preview(field: "text", limit: 180))
        try finish(&empty)
        let result = try VLLMContract.parse(empty.completedResponse())
        expectNil(result.insight)
    }
}
