import Foundation
import GlanceCore

/// Explicit opt-in integration check. Sends synthetic text only to the shared local server.
@MainActor
func runLiveStreamingCheck() async throws {
    let client = VLLMClient(), configuration = LocalServerConfiguration()
    let selected = "Error: listen EADDRINUSE: address already in use :::3000"
    let started = Date()
    var insightUpdates = 0
    var insightFirst: Double?
    let result = try await client.infer(context: InferenceContext(app: "Synthetic streaming check", window: "Test",
        selection: selected, jpeg: Data(), previous: [], detail: .medium), configuration: configuration, timeout: 60, onText: { _ in
            insightUpdates += 1
            if insightFirst == nil { insightFirst = Date().timeIntervalSince(started) }
        })
    guard let insight = result.insight, insightUpdates > 1 else { throw InferenceError.invalidResponse }
    let insightTotal = Date().timeIntervalSince(started)
    let chatStarted = Date()
    var chatUpdates = 0
    var chatFirst: Double?
    _ = try await client.followUp(context: FollowUpContext(app: "Synthetic streaming check", selection: selected, insight: insight.text),
        turns: [], question: "Explain the steps to identify the process on macOS and choose another port without stopping anything.",
        detail: .medium, configuration: configuration, onText: { _ in
            chatUpdates += 1
            if chatFirst == nil { chatFirst = Date().timeIntervalSince(chatStarted) }
        })
    guard chatUpdates > 1 else { throw InferenceError.invalidResponse }
    let report: [String: Any] = ["insight_updates": insightUpdates, "insight_first_seconds": insightFirst!,
        "insight_total_seconds": insightTotal, "chat_updates": chatUpdates, "chat_first_seconds": chatFirst!,
        "chat_total_seconds": Date().timeIntervalSince(chatStarted), "endpoint": configuration.baseURL,
        "model": configuration.model, "passed": true]
    let data = try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
    try data.write(to: URL(fileURLWithPath: ".build/live-streaming-result.json"))
    print(String(decoding: data, as: UTF8.self))
}
