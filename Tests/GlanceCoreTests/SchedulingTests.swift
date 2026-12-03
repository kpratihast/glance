import Foundation
import GlanceCore

final class SchedulingTests: CheckSuite {
    let now = Date(timeIntervalSince1970: 10_000)

    func testAdmissionReservesImmediatelyAndCanceledRequestsStillCount() {
        var budget = RequestBudget()
        expect(budget.reserve(now: now))
        expectFalse(budget.reserve(now: now.addingTimeInterval(0.99)))
        expectEqual(budget.count(at: now), 1)
        expect(budget.reserve(now: now.addingTimeInterval(1)))
    }
    func testPresentationDoesNotDelayTheNextSelection() {
        var budget = RequestBudget()
        expect(budget.reserve(now: now))
        budget.presented(at: now.addingTimeInterval(3))
        expect(budget.reserve(now: now.addingTimeInterval(3)))
        expectFalse(budget.reserve(now: now.addingTimeInterval(3.99)))
    }
    func testRollingMinuteDoesNotResetAtClockMinuteBoundary() {
        let attempts = (0..<12).map { now.addingTimeInterval(Double($0 * 5)) }
        var budget = RequestBudget(attempts: attempts)
        expectFalse(budget.reserve(now: now.addingTimeInterval(59)))
        expect(budget.reserve(now: now.addingTimeInterval(60)))
    }
    func testRapidSelectionsStillRespectTheRollingMinuteLimit() {
        var budget = RequestBudget()
        for second in 0..<12 { expect(budget.reserve(now: now.addingTimeInterval(Double(second)))) }
        expectFalse(budget.reserve(now: now.addingTimeInterval(12)))
        expectEqual(budget.nextEligible(at: now.addingTimeInterval(12)), now.addingTimeInterval(60))
        expect(budget.reserve(now: now.addingTimeInterval(60)))
    }
    func testRestoredRollingHourPreventsRestartBypass() {
        let attempts = (0..<300).map { now.addingTimeInterval(Double($0 * 5 - 1_495)) }
        var budget = RequestBudget(attempts: attempts)
        expectFalse(budget.reserve(now: now.addingTimeInterval(5)))
        expectEqual(budget.nextEligible(at: now), now.addingTimeInterval(2_105))
        expect(budget.reserve(now: now.addingTimeInterval(2_105)))
        expectEqual(budget.count(at: now.addingTimeInterval(2_105)), 300)
    }
    func testOldAttemptsExpireAndBackwardClockDoesNotFreeBudget() {
        var budget = RequestBudget(attempts: [now.addingTimeInterval(-3_600), now.addingTimeInterval(30)])
        budget.prune(now: now)
        expectEqual(budget.count(at: now), 1)
        expectFalse(budget.reserve(now: now))
    }
    func testSelectionDebounceThenConsumeDoesNotRetrigger() {
        var tracker = SelectionTracker()
        tracker.observe("window:range:text", at: 1)
        expectFalse(tracker.isReady(at: 1.49))
        expect(tracker.isReady(at: 1.5))
        tracker.consume()
        tracker.observe("window:range:text", at: 2)
        expectFalse(tracker.isReady(at: 100))
    }
    func testChangedSelectionRestartsDebounceAndClearingRearms() {
        var tracker = SelectionTracker()
        tracker.observe("A", at: 0)
        tracker.observe("B", at: 0.4)
        expectFalse(tracker.isReady(at: 0.5))
        expect(tracker.isReady(at: 0.9))
        tracker.consume()
        tracker.observe(nil, at: 1)
        expectFalse(tracker.isReady(at: 10))
        tracker.observe("B", at: 11)
        expect(tracker.isReady(at: 11.5))
    }
    func testRateLimitedSelectionRemainsEligibleWithoutOldPayloadQueue() {
        var tracker = SelectionTracker()
        tracker.observe("first", at: 0)
        expect(tracker.isReady(at: 5))
        tracker.observe("latest", at: 6)
        expectFalse(tracker.isReady(at: 6))
        expect(tracker.isReady(at: 6.5))
        expectEqual(tracker.fingerprint, "latest")
    }
    func testTransientFailureWaitsThirtySecondsButNewSelectionDoesNot() {
        var tracker = SelectionTracker()
        tracker.observe("A", at: 0); tracker.consume(); tracker.transientFailure(at: 1)
        expectFalse(tracker.isReady(at: 30.99))
        expect(tracker.isReady(at: 31))
        tracker.observe("B", at: 3)
        expect(tracker.isReady(at: 3.5))
    }
    func testOldCallbacksRejectedAfterRevisionAndAfterOffOn() {
        var fence = ContextFence()
        let initial = fence.ticket
        expect(fence.accepts(initial))
        fence.change()
        expectFalse(fence.accepts(initial))
        let next = fence.ticket
        fence.restart()
        expectFalse(fence.accepts(initial))
        expectFalse(fence.accepts(next))
    }
    func testDedupeIgnoresCaseAndPunctuationAndUsesOnlyLastFive() {
        expect(InsightDedupe.isRepeat("Check PORT 3000!", previous: ["Check port 3000."]))
        expect(InsightDedupe.isRepeat("Check which process occupies port 3000", previous: ["Check which process already occupies port 3000"]))
        expectFalse(InsightDedupe.isRepeat("Check port 3000", previous: ["Check port 3000", "1", "2", "3", "4", "5"]))
    }
    func testVisualSignatureIgnoresTinyNoiseButDetectsLocalErrorRegion() {
        let black = VisualSignature(pixels: .init(repeating: 0, count: 16_384))
        let noise = VisualSignature(pixels: .init(repeating: 1, count: 16_384))
        expectFalse(black.meaningfullyDiffers(from: noise))
        var changed = [UInt8](repeating: 0, count: 16_384)
        for index in 1_024..<1_152 { changed[index] = 60 }
        expect(black.meaningfullyDiffers(from: VisualSignature(pixels: changed)))
    }
}
