import Foundation

@main
struct RunChecks {
    static func main() async {
        if CommandLine.arguments.contains("--live-stream-check") {
            do { try await runLiveStreamingCheck() }
            catch { print("Live streaming check failed: \(error)"); exit(1) }
            return
        }
        let cases: [(String, () async throws -> Void)] = [
            ("VLLMTests.testProviderURLAndKeySerialization", { try VLLMTests().testProviderURLAndKeySerialization() }),
            ("TransportTests.testHostedProviderUsesBearerAndProviderBasePath", { let suite = TransportTests(); defer { suite.tearDown() }; try await suite.testHostedProviderUsesBearerAndProviderBasePath() }),
            ("TransportTests.testHostedModelDiscoveryUsesBearer", { let suite = TransportTests(); defer { suite.tearDown() }; try await suite.testHostedModelDiscoveryUsesBearer() }),
            ("StreamingTests.testReadablePreviewSurvivesFinalFormattingAndLength", { try StreamingTests().testReadablePreviewSurvivesFinalFormattingAndLength() }),
            ("VLLMTests.testReadableModelFormattingDoesNotDiscardAnInsight", { try VLLMTests().testReadableModelFormattingDoesNotDiscardAnInsight() }),
            ("TransportTests.testStreamingPublishesBeforeNetworkCompletion", { let suite = TransportTests(); defer { suite.tearDown() }; try await suite.testStreamingPublishesBeforeNetworkCompletion() }),
            ("TransportTests.testCancellingStreamingClosesTransport", { let suite = TransportTests(); defer { suite.tearDown() }; try await suite.testCancellingStreamingClosesTransport() }),

            ("StreamingTests.testFragmentsExposeOnlyDecodedAnswerAndTrackUsage", { try StreamingTests().testFragmentsExposeOnlyDecodedAnswerAndTrackUsage() }),
            ("StreamingTests.testPartialEscapesAndUnicodeNeverLeakJSON", { try StreamingTests().testPartialEscapesAndUnicodeNeverLeakJSON() }),
            ("StreamingTests.testTruncationRefusalAndMalformedStreamsFailClosed", { try StreamingTests().testTruncationRefusalAndMalformedStreamsFailClosed() }),
            ("StreamingTests.testPreviewLimitsAndEmptyInsights", { try StreamingTests().testPreviewLimitsAndEmptyInsights() }),

            ("VLLMTests.testTextOnlyRequestsAndSavedConfigurationCompatibility", { try VLLMTests().testTextOnlyRequestsAndSavedConfigurationCompatibility() }),
            ("VLLMTests.testSharedServerDefaultAndLegacyMigration", { try VLLMTests().testSharedServerDefaultAndLegacyMigration() }),
            ("FollowUpTests.testContextHistoryAndQuestionRemainTextOnly", { try FollowUpTests().testContextHistoryAndQuestionRemainTextOnly() }),
            ("FollowUpTests.testFollowUpValidationAndCompleteness", { try FollowUpTests().testFollowUpValidationAndCompleteness() }),
            ("VLLMTests.testResponseDetailContracts", { try VLLMTests().testResponseDetailContracts() }),
            ("TransportTests.testModelDiscoveryUsesLocalServerWithoutCredentials", { let suite = TransportTests(); defer { suite.tearDown() }; try await suite.testModelDiscoveryUsesLocalServerWithoutCredentials() }),
            ("TransportTests.testEmptyModelListDoesNotFallBackToCloud", { let suite = TransportTests(); defer { suite.tearDown() }; try await suite.testEmptyModelListDoesNotFallBackToCloud() }),
            ("TransportTests.testRemoteEndpointRejectedBeforeAnyNetworkRequest", { let suite = TransportTests(); defer { suite.tearDown() }; try await suite.testRemoteEndpointRejectedBeforeAnyNetworkRequest() }),
            ("VLLMTests.testEndpointRejectsRemoteHostsCredentialsAndUnexpectedPaths", { VLLMTests().testEndpointRejectsRemoteHostsCredentialsAndUnexpectedPaths() }),
            ("VLLMTests.testEndpointAcceptsOnlyExplicitLoopbackURLs", { try VLLMTests().testEndpointAcceptsOnlyExplicitLoopbackURLs() }),
            ("HotkeyTests.testTwoIsolatedFnTapsToggleOnce", { let suite = HotkeyTests(); suite.testTwoIsolatedFnTapsToggleOnce() }),
            ("HotkeyTests.testNavigationFlagsAndHeldFnDoNotCountAsTaps", { let suite = HotkeyTests(); suite.testNavigationFlagsAndHeldFnDoNotCountAsTaps() }),
            ("HotkeyTests.testOtherKeysAndModifiersBetweenTapsResetTheSequence", { let suite = HotkeyTests(); suite.testOtherKeysAndModifiersBetweenTapsResetTheSequence() }),
            ("HotkeyTests.testTapOutsideDoubleTapWindowDoesNotToggle", { let suite = HotkeyTests(); suite.testTapOutsideDoubleTapWindowDoesNotToggle() }),
            ("TransportTests.testCancellationStopsTheUnderlyingNetworkRequest", { let suite = TransportTests(); defer { suite.tearDown() }; try await suite.testCancellationStopsTheUnderlyingNetworkRequest() }),
            ("TransportTests.testRetryAfterSupportsBothSecondsAndHTTPDate", { let suite = TransportTests(); defer { suite.tearDown() }; suite.testRetryAfterSupportsBothSecondsAndHTTPDate() }),
            ("VLLMTests.testParsesAnswerAfterReasoningAndTracksUsage", { let suite = VLLMTests(); defer { suite.tearDown() }; try suite.testParsesAnswerAfterReasoningAndTracksUsage() }),
            ("VLLMTests.testEmptyArrayIsARealAbstention", { let suite = VLLMTests(); defer { suite.tearDown() }; try suite.testEmptyArrayIsARealAbstention() }),
            ("VLLMTests.testIncompleteValidLookingAnswerIsNeverShown", { let suite = VLLMTests(); defer { suite.tearDown() }; try suite.testIncompleteValidLookingAnswerIsNeverShown() }),
            ("VLLMTests.testRefusalIsNotCountedAsAbstention", { let suite = VLLMTests(); defer { suite.tearDown() }; try suite.testRefusalIsNotCountedAsAbstention() }),
            ("VLLMTests.testRejectsMalformedAndOutOfContractPayloads", { let suite = VLLMTests(); defer { suite.tearDown() }; try suite.testRejectsMalformedAndOutOfContractPayloads() }),
            ("VLLMTests.testVerbosityTargetsPreserveReadableTextButRejectRunawaySize", { let suite = VLLMTests(); defer { suite.tearDown() }; try suite.testVerbosityTargetsPreserveReadableTextButRejectRunawaySize() }),
            ("VLLMTests.testRequestIsLocalAndSourceCannotBecomeInstructions", { let suite = VLLMTests(); defer { suite.tearDown() }; try suite.testRequestIsLocalAndSourceCannotBecomeInstructions() }),
            ("TransportTests.testHTTPTransportUsesLoopbackWithoutAuthorization", { let suite = TransportTests(); defer { suite.tearDown() }; try await suite.testHTTPTransportUsesLoopbackWithoutAuthorization() }),
            ("TransportTests.testHTTPErrorDoesNotExposeProviderBodyAndPreservesRetryAfter", { let suite = TransportTests(); defer { suite.tearDown() }; try await suite.testHTTPErrorDoesNotExposeProviderBodyAndPreservesRetryAfter() }),
            ("SchedulingTests.testAdmissionReservesImmediatelyAndCanceledRequestsStillCount", { let suite = SchedulingTests(); defer { suite.tearDown() }; suite.testAdmissionReservesImmediatelyAndCanceledRequestsStillCount() }),
            ("SchedulingTests.testPresentationDoesNotDelayTheNextSelection", { let suite = SchedulingTests(); defer { suite.tearDown() }; suite.testPresentationDoesNotDelayTheNextSelection() }),
            ("SchedulingTests.testRollingMinuteDoesNotResetAtClockMinuteBoundary", { let suite = SchedulingTests(); defer { suite.tearDown() }; suite.testRollingMinuteDoesNotResetAtClockMinuteBoundary() }),
            ("SchedulingTests.testRapidSelectionsStillRespectTheRollingMinuteLimit", { SchedulingTests().testRapidSelectionsStillRespectTheRollingMinuteLimit() }),
            ("SchedulingTests.testRestoredRollingHourPreventsRestartBypass", { let suite = SchedulingTests(); defer { suite.tearDown() }; suite.testRestoredRollingHourPreventsRestartBypass() }),
            ("SchedulingTests.testOldAttemptsExpireAndBackwardClockDoesNotFreeBudget", { let suite = SchedulingTests(); defer { suite.tearDown() }; suite.testOldAttemptsExpireAndBackwardClockDoesNotFreeBudget() }),
            ("SchedulingTests.testSelectionDebounceThenConsumeDoesNotRetrigger", { let suite = SchedulingTests(); defer { suite.tearDown() }; suite.testSelectionDebounceThenConsumeDoesNotRetrigger() }),
            ("SchedulingTests.testChangedSelectionRestartsDebounceAndClearingRearms", { let suite = SchedulingTests(); defer { suite.tearDown() }; suite.testChangedSelectionRestartsDebounceAndClearingRearms() }),
            ("SchedulingTests.testRateLimitedSelectionRemainsEligibleWithoutOldPayloadQueue", { let suite = SchedulingTests(); defer { suite.tearDown() }; suite.testRateLimitedSelectionRemainsEligibleWithoutOldPayloadQueue() }),
            ("SchedulingTests.testTransientFailureWaitsThirtySecondsButNewSelectionDoesNot", { let suite = SchedulingTests(); defer { suite.tearDown() }; suite.testTransientFailureWaitsThirtySecondsButNewSelectionDoesNot() }),
            ("SchedulingTests.testOldCallbacksRejectedAfterRevisionAndAfterOffOn", { let suite = SchedulingTests(); defer { suite.tearDown() }; suite.testOldCallbacksRejectedAfterRevisionAndAfterOffOn() }),
            ("SchedulingTests.testDedupeIgnoresCaseAndPunctuationAndUsesOnlyLastFive", { let suite = SchedulingTests(); defer { suite.tearDown() }; suite.testDedupeIgnoresCaseAndPunctuationAndUsesOnlyLastFive() }),
            ("SchedulingTests.testVisualSignatureIgnoresTinyNoiseButDetectsLocalErrorRegion", { let suite = SchedulingTests(); defer { suite.tearDown() }; suite.testVisualSignatureIgnoresTinyNoiseButDetectsLocalErrorRegion() })
        ]
        var passed = 0
        var results: [[String: Any]] = []
        for (name, run) in cases {
            let before = CheckLog.count
            do { try await run() } catch { fail("Unhandled error in \(name): \(error)") }
            let success = CheckLog.count == before
            if success { passed += 1 }
            print("\(success ? "PASS" : "FAIL") \(name)")
            results.append(["name": name, "passed": success])
        }
        CheckLog.failures.forEach { print($0) }
        print("\(passed)/\(cases.count) checks passed")
        let report: [String: Any] = ["passed": passed, "total": cases.count, "failures": CheckLog.failures, "checks": results]
        if let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: URL(fileURLWithPath: ".build/check-results.json"))
        }
        if CheckLog.count > 0 { exit(1) }
    }
}
