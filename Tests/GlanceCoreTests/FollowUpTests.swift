import Foundation
import GlanceCore

final class FollowUpTests: CheckSuite {
    private let context = FollowUpContext(app: "TextEdit", selection: "Error: EADDRINUSE port 3000", insight: "Check which process occupies port 3000.")
    private func response(_ object: [String: Any], finish: String = "stop", refusal: String? = nil) throws -> Data {
        var message: [String: Any] = ["role": "assistant", "content": String(decoding: try JSONSerialization.data(withJSONObject: object), as: UTF8.self)]
        if let refusal { message["refusal"] = refusal }
        return try JSONSerialization.data(withJSONObject: ["choices": [["finish_reason": finish, "message": message]]])
    }
    func testContextHistoryAndQuestionRemainTextOnly() throws {
        let turns = (0..<10).map { FollowUpTurn(question: "question \($0)", answer: "answer \($0)") }
        let data = try FollowUpContract.requestBody(context: context, turns: turns, question: "How do I check it?", detail: .medium, model: "local")
        let object = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        let messages = object["messages"] as! [[String: Any]]
        expectEqual(messages.count, 16) // system + frozen source + initial insight + six pairs + question
        let initial = try JSONSerialization.jsonObject(with: Data((messages[2]["content"] as! String).utf8)) as! [String: String]
        expectEqual(initial["answer"], context.insight)
        for message in messages where message["role"] as? String == "assistant" {
            let payload = try JSONSerialization.jsonObject(with: Data((message["content"] as! String).utf8)) as! [String: String]
            expectEqual(Set(payload.keys), ["answer"])
        }
        expectEqual(messages[3]["content"] as? String, "question 4")
        expectEqual(messages.last?["content"] as? String, "How do I check it?")
        expect((messages[1]["content"] as? String)?.contains("EADDRINUSE") == true)
        expectFalse(String(decoding: data, as: UTF8.self).contains("image_url"))
        expectThrows(try FollowUpContract.requestBody(context: context, turns: [], question: "  ", detail: .direct, model: "local"))
        expectThrows(try FollowUpContract.requestBody(context: context, turns: [], question: String(repeating: "a", count: 2001), detail: .direct, model: "local"))
    }
    func testFollowUpValidationAndCompleteness() throws {
        let answer = "Run lsof -i :3000.\nThen inspect the process before stopping it."
        let parsed = try FollowUpContract.parse(response(["answer": answer]), detail: .medium)
        expectEqual(parsed, answer)
        expectThrows(try FollowUpContract.parse(response(["answer": "Valid-looking partial answer"], finish: "length"), detail: .medium))
        expectThrows(try FollowUpContract.parse(response(["answer": ""], refusal: "Declined"), detail: .medium))
        expectThrows(try FollowUpContract.parse(response(["answer": "ok", "action": "execute"]), detail: .medium))
        expectThrows(try FollowUpContract.parse(response(["answer": "  "]), detail: .direct))
        let verbose = Array(repeating: "word", count: 65).joined(separator: " ")
        let accepted = try FollowUpContract.parse(response(["answer": verbose]), detail: .direct)
        expectEqual(accepted, verbose)
        expectThrows(try FollowUpContract.parse(response(["answer": String(repeating: "x", count: Config.maximumResponseCharacters + 1)]), detail: .high))
    }
}
