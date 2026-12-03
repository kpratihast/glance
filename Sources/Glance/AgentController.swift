import AppKit
import ApplicationServices
import GlanceCore
import OSLog

@MainActor
final class AgentController: NSObject {
    private let logger = Logger(subsystem: "dev.glance.prototype", category: "inference")
    private let ax = AXReader()
    private let sampler = ScreenSampler()
    private let client = VLLMClient()
    private let modelService = LocalModelService()
    private var connection: Task<Void, Never>?
    private var chatContext: FollowUpContext?
    private var chatTurns: [FollowUpTurn] = []
    private var chatTask: Task<Void, Never>?
    private var chatRequestID: UUID?
    private var conversationID = UUID()
    private var lastInsight: Insight?
    private var lastInsightSource = ""
    private var lastInsightSeconds: Double?
    private let overlay = OverlayPresenter()
    private let hotkeys = HotkeyService()
    private var settings: SettingsWindow?
    private var statusItem: NSStatusItem!
    private let menuStatus = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let menuCount = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let menuToggle = NSMenuItem(title: "", action: #selector(toggle), keyEquivalent: "")
    private var ticker: Timer?
    private var observers: [NSObjectProtocol] = []
    private var polling: Task<Void, Never>?
    private var request: Task<Void, Never>?
    private var requestID: UUID?
    private var streamingInsightID: UUID?
    private var streamingInsightText = ""
    private var testInFlight = false
    private var pendingPermissionStart = false
    private let persistsObservation = !CommandLine.arguments.contains("--smoke-test") && !CommandLine.arguments.contains("--connection-test")
    private(set) var configuration: LocalServerConfiguration
    private var fence = ContextFence()
    private var selection = SelectionTracker()
    private var snapshot: SourceSnapshot?
    private var baseline: VisualSignature?
    private var lastSample: TimeInterval = 0
    private var backoffUntil = Date.distantPast
    private var previous: [String] = []
    private var budget: RequestBudget
    private(set) var enabled = false
    private(set) var statusDetail = "Off — ready when you are"
    var hourlyCount: Int { budget.count(at: Date()) }
    var observationRequested: Bool { enabled || pendingPermissionStart }

    override init() {
        if let data = UserDefaults.standard.data(forKey: "localServerConfiguration"),
           let saved = try? JSONDecoder().decode(LocalServerConfiguration.self, from: data), (try? saved.validatedURL()) != nil {
            configuration = saved.migratedForSharedServer
        } else { configuration = LocalServerConfiguration() }
        configuration.apiKey = (try? ProviderKeychain.read(configuration)) ?? ""
        budget = RequestBudget(attempts: (UserDefaults.standard.array(forKey: "dispatchTimestamps") as? [Double] ?? []).map(Date.init(timeIntervalSince1970:)))
        super.init()
        if let data = try? JSONEncoder().encode(configuration) {
            UserDefaults.standard.set(data, forKey: "localServerConfiguration")
        }
    }

    func launch() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        hotkeys.toggle = { [weak self] in self?.toggle() }
        hotkeys.dismiss = { [weak self] in self?.dismiss() }
        overlay.onClose = { [weak self] in self?.dismiss() }
        overlay.onDetailChange = { [weak self] in
            guard let self else { return }
            if self.overlay.isChatEngaged { self.overlay.setActivity("Detail applies to your next reply"); return }
            self.invalidate(); self.selection.reset(); self.previous.removeAll()
            self.overlay.setActivity("Detail updated · select text to use it")
        }
        overlay.onSubmit = { [weak self] question in self?.askFollowUp(question) }
        overlay.onCancelChat = { [weak self] in self?.cancelFollowUp() }
        overlay.onChatEngaged = { [weak self] in
            self?.invalidate(); self?.overlay.setActivity("Chat · select new text anytime")
        }
        overlay.onClear = { [weak self] in self?.clearConversation() }
        hotkeys.start()
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.stop(reason: "Paused — toggle on again after unlocking") }
            })
        }
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(screenLocked), name: NSNotification.Name("com.apple.screenIsLocked"), object: nil)
        ticker = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if self.pendingPermissionStart, self.permissionProblem == nil, !self.testInFlight {
                    self.pendingPermissionStart = false
                    self.start()
                    if self.enabled { self.settings?.window?.orderOut(nil) }
                }
                self.refreshMenu(); self.settings?.refresh()
            }
        }
        refreshMenu()
        if persistsObservation, UserDefaults.standard.bool(forKey: "observationEnabled") { start() }
        else if let problem = permissionProblem {
            statusDetail = "Needs Setup — " + problem
            overlay.showSetupNeeded(problem)
            showSettings()
        }
    }

    @objc private func screenLocked() { stop(reason: "Paused — toggle on again after unlocking") }
    @objc func toggle() { observationRequested ? stop() : start() }

    private var permissionProblem: String? {
        if !AXIsProcessTrusted() {
            return "Glance needs Accessibility access to read highlighted text. Enable Glance in Privacy & Security → Device Control and Data Access."
        }
        if configuration.includeScreenshots && !CGPreflightScreenCaptureAccess() {
            return "Screenshot context needs Screen Recording access. Enable Glance in Privacy & Security → Screen & System Audio Recording, then reopen it if macOS asks."
        }
        return nil
    }
    private func rememberObservation(_ enabled: Bool) {
        if persistsObservation { UserDefaults.standard.set(enabled, forKey: "observationEnabled") }
    }
    private func waitForPermissions(_ problem: String) {
        stop(reason: "Needs Setup — " + problem, preserveIntent: true)
        pendingPermissionStart = true
        rememberObservation(true)
        overlay.showSetupNeeded(problem)
        showSettings(); settings?.setFeedback("Observation will resume when the required access is available.")
    }
    func start() {
        guard !testInFlight else { statusDetail = "Wait for the connection test to finish"; refreshMenu(); return }
        guard (try? configuration.validatedURL()) != nil, !configuration.model.isEmpty else {
            statusDetail = "Needs Setup — configure the local server in Settings"
            showSettings(); refreshMenu(); return
        }
        if let problem = permissionProblem { waitForPermissions(problem); return }
        pendingPermissionStart = false
        guard !enabled else { return }
        fence.restart(); selection.reset(); snapshot = nil; baseline = nil
        enabled = true; rememberObservation(true)
        statusDetail = "On — connecting to your provider"
        hotkeys.start() // Trust may have been granted since launch.
        overlay.showReady(); overlay.setActivity("Connecting to your provider…")
        connection = Task { [weak self] in
            guard let self else { return }
            do {
                try await self.modelService.checkConnection(self.configuration)
                guard self.enabled, !Task.isCancelled else { return }
                self.statusDetail = "On — select text for an insight"
                self.overlay.setActivity("Ready · select text in another app")
                self.polling = Task { [weak self] in
                    while !Task.isCancelled {
                        guard let self, self.enabled else { return }
                        await self.poll()
                        do { try await Task.sleep(nanoseconds: UInt64(Config.selectionPollInterval * 1_000_000_000)) } catch { return }
                    }
                }
            } catch {
                guard self.enabled, !Task.isCancelled else { return }
                self.stop(reason: "Needs Setup — " + error.localizedDescription)
                self.showSettings(); self.settings?.setFeedback(error.localizedDescription)
            }
        }
        refreshMenu()
    }

    func stop(reason: String = "Off — ready when you are", preserveIntent: Bool = false) {
        if !preserveIntent { pendingPermissionStart = false; rememberObservation(false) }
        enabled = false; fence.restart()
        connection?.cancel(); connection = nil
        polling?.cancel(); polling = nil
        cancelFollowUp(); cancelRequest(); overlay.hide(); selection.reset(); snapshot = nil; baseline = nil; previous.removeAll()
        statusDetail = reason
        refreshMenu(); settings?.refresh()
    }

    private func discardStreamingInsight() {
        guard streamingInsightID != nil else { return }
        streamingInsightID = nil; streamingInsightText = ""
        guard overlay.panel != nil else { return }
        overlay.showReady(enabled: enabled)
    }
    private func cancelRequest() {
        request?.cancel(); request = nil; requestID = nil
        discardStreamingInsight()
    }
    // Discard a stale preview without resurrecting an older answer.
    private func invalidate() {
        fence.change(); cancelRequest()
        overlay.setActivity("Select new text for another insight")
    }
    func dismiss() {
        cancelFollowUp(); overlay.hide()
        if enabled { selection.consume(); invalidate(); statusDetail = "On — card closed; select new text or Show insight"; refreshMenu() }
    }

    private func currentSource() async -> SourceSnapshot? {
        guard let app = NSWorkspace.shared.frontmostApplication, app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return nil }
        let source = await ax.read(pid: app.processIdentifier, appName: app.localizedName ?? "Unknown app")
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier else { return nil }
        return source
    }

    private func poll() async {
        guard enabled, !Task.isCancelled else { return }
        if let problem = permissionProblem { waitForPermissions(problem); return }
        // Only suspend selection processing while the user is actively typing in the card.
        // Leaving the card immediately restores selection observation, even after chat.
        guard overlay.panel?.isKeyWindow != true else { return }
        let ticket = fence.ticket
        guard let source = await currentSource() else {
            guard enabled, !Task.isCancelled else { return }
            if snapshot != nil { invalidate(); snapshot = nil; selection.reset(); baseline = nil }
            statusDetail = "On — select text in another app"; return
        }
        guard enabled, !Task.isCancelled, fence.accepts(ticket) else { return }
        if source.identity != snapshot?.identity || source.selectionFingerprint != snapshot?.selectionFingerprint {
            invalidate()
            baseline = nil
        }
        snapshot = source
        guard (!configuration.includeScreenshots || source.onPrimaryDisplay), !source.secure else {
            invalidate(); baseline = nil; selection.reset()
            statusDetail = "Paused — focus a supported window on the primary display"; return
        }
        let now = ProcessInfo.processInfo.systemUptime
        selection.observe(source.selectionFingerprint, at: now)
        guard source.selectionFingerprint != nil else {
            let hint: String
            if source.selection == nil {
                hint = source.appName == "Code" ? "VS Code: enable Screen Reader Optimized mode (⇧⌥F1)" : "\(source.appName) doesn’t expose selected text"
            } else { hint = "Select at least three characters for an insight" }
            statusDetail = "On — " + hint
            overlay.setActivity(hint)
            return
        }
        // Selection-only v0: sample visuals while a selection is active, never idle screenshots.
        if configuration.includeScreenshots, (!selection.consumed || request != nil), now - lastSample >= Config.visualSampleInterval {
            let before = fence.ticket
            do {
                let frame = try await sampler.capture(includeJPEG: false, region: source.windowBounds)
                guard enabled, !Task.isCancelled, fence.accepts(before) else { return }
                if let baseline {
                    if frame.signature.meaningfullyDiffers(from: baseline) { invalidate(); self.baseline = frame.signature }
                } else { baseline = frame.signature }
                lastSample = now
            } catch {
                guard enabled, !Task.isCancelled else { return }
                statusDetail = "Screen capture failed — check Settings"; return
            }
        }
        guard enabled, request == nil, !testInFlight, Date() >= backoffUntil, selection.isReady(at: now) else { return }
        let eligible = budget.nextEligible(at: Date())
        guard eligible <= Date() else { statusDetail = "On — waiting for request budget (\(max(1, Int(ceil(eligible.timeIntervalSinceNow))))s)"; return }
        dispatch(source)
    }

    private func dispatch(_ source: SourceSnapshot) {
        cancelFollowUp() // A fresh selection supersedes any pending follow-up.

        let id = UUID(), ticket = fence.ticket
        let originalVisual = baseline
        requestID = id
        statusDetail = "On — preparing context"
        overlay.setActivity("Reading your selection…")
        request = Task { [weak self] in
            guard let self else { return }
            defer {
                if self.streamingInsightID == id {
                    self.discardStreamingInsight()
                    self.overlay.setActivity(self.statusDetail)
                }
                if self.requestID == id { self.request = nil; self.requestID = nil; self.refreshMenu() }
            }
            var dispatched = false
            let started = ProcessInfo.processInfo.systemUptime
            do {
                let frame = self.configuration.includeScreenshots ? try await self.sampler.capture(includeJPEG: true, region: source.windowBounds) : nil
                let jpeg = frame?.jpeg ?? Data()
                guard let current = await self.currentSource(), self.enabled, self.fence.accepts(ticket), !Task.isCancelled,
                      current.identity == source.identity,
                      current.selectionFingerprint == source.selectionFingerprint, !current.secure,
                      (!self.configuration.includeScreenshots || current.onPrimaryDisplay) else { return }
                guard self.budget.reserve(now: Date()) else { return }
                self.persistBudget(); self.selection.consume(); dispatched = true
                self.statusDetail = "On — asking your local model"
                self.overlay.setActivity("Thinking locally… Keep the selection steady")
                self.logger.info("request=\(id.uuidString, privacy: .public) image_width=\(frame?.width ?? 0) image_height=\(frame?.height ?? 0) image_bytes=\(jpeg.count)")
                let rawText = source.selection ?? ""
                let context = InferenceContext(app: source.appName, window: source.title,
                    selection: String(rawText.prefix(Config.selectionCharacterLimit)), selectionAvailable: source.selection != nil,
                    selectionTruncated: rawText.count > Config.selectionCharacterLimit, jpeg: jpeg, previous: self.previous, detail: self.overlay.detail)
                let result = try await self.client.infer(context: context, configuration: self.configuration,
                    timeout: context.detail == .high ? 30 : Config.requestDeadline, onText: { [weak self] text in
                        guard let self, self.enabled, self.requestID == id, self.fence.accepts(ticket), !Task.isCancelled,
                              NSWorkspace.shared.frontmostApplication?.processIdentifier == source.pid else { return }
                        if self.streamingInsightID != id {
                            self.streamingInsightID = id
                            self.overlay.beginStreamingInsight(source: source.appName)
                        }
                        self.streamingInsightText = text
                        self.overlay.updateStreamingInsight(text)
                    })
                guard self.enabled, self.fence.accepts(ticket), !Task.isCancelled else { return }
                let freshFrame = self.configuration.includeScreenshots ? try await self.sampler.capture(includeJPEG: false, region: source.windowBounds) : nil
                let visualUnchanged: Bool
                if let initial = originalVisual ?? frame?.signature, let freshFrame {
                    visualUnchanged = !initial.meaningfullyDiffers(from: freshFrame.signature)
                } else { visualUnchanged = !self.configuration.includeScreenshots }
                guard let fresh = await self.currentSource(), self.enabled, self.fence.accepts(ticket), !Task.isCancelled,
                      fresh.identity == source.identity, fresh.selectionFingerprint == source.selectionFingerprint,
                      (!self.configuration.includeScreenshots || fresh.onPrimaryDisplay), !fresh.secure, visualUnchanged else {
                    self.statusDetail = "On — discarded a response after context changed"
                    self.logOutcome("stale", id: id, started: started, result: result); return
                }
                guard let insight = result.insight else {
                    self.statusDetail = "On — no useful insight for this selection"
                    self.overlay.setActivity("Nothing useful to add · select other text")
                    self.logOutcome("none", id: id, started: started, result: result); return
                }
                guard !InsightDedupe.isRepeat(insight.text, previous: self.previous) else {
                    self.statusDetail = "On — skipped a repeated insight"
                    self.overlay.setActivity("Already covered · select other text")
                    self.logOutcome("duplicate", id: id, started: started, result: result); return
                }
                self.previous.append(insight.text); self.previous = Array(self.previous.suffix(5))
                self.budget.presented(at: Date())
                let elapsed = ProcessInfo.processInfo.systemUptime - started
                self.lastInsight = insight; self.lastInsightSource = source.appName; self.lastInsightSeconds = elapsed
                self.cancelFollowUp(); self.conversationID = UUID()
                self.chatContext = FollowUpContext(app: source.appName, selection: context.selection, insight: insight.text)
                self.chatTurns.removeAll()
                self.streamingInsightID = nil; self.streamingInsightText = ""
                self.overlay.show(insight, source: source.appName, seconds: elapsed)
                self.overlay.setChatAvailable(true)
                self.statusDetail = "On — insight shown; Esc dismisses"
                self.logOutcome("shown", id: id, started: started, result: result)
            } catch {
                guard self.enabled, self.fence.accepts(ticket), !Task.isCancelled else { return }
                let outputFailure = [InferenceError.invalidInsight, .invalidResponse, .incomplete, .refusal].contains(error as? InferenceError ?? .timeout)
                if dispatched && !outputFailure { self.selection.transientFailure(at: ProcessInfo.processInfo.systemUptime) }
                self.handle(error)
                if self.enabled { self.showInsightFailure(source: source.appName, message: self.localFailureMessage(error)) }
                self.logOutcome("failure", id: id, started: started)
            }
        }
    }

    private func showInsightFailure(source: String, message: String) {
        let partial = streamingInsightText
        streamingInsightID = nil; streamingInsightText = ""
        overlay.showInterruptedInsight(source: source, partial: partial, message: message)
    }

    private func handle(_ error: Error) {
        if case InferenceError.http(let code, let retry) = error {
            if [400, 401, 403, 404, 422].contains(code) {
                stop(reason: "Needs Setup — " + error.localizedDescription); settings?.setFeedback(error.localizedDescription); return
            }
            if code == 429 { backoffUntil = Date().addingTimeInterval(max(60, retry ?? 60)) }
        }
        statusDetail = "On — " + localFailureMessage(error)
    }

    private func localFailureMessage(_ error: Error) -> String {
        if let error = error as? InferenceError { return error.localizedDescription }
        if let error = error as? LocalServerError { return error.localizedDescription }
        if let error = error as? ModelConnectionError { return error.localizedDescription }
        if let error = error as? URLError, error.code == .timedOut { return "The local model exceeded its deadline; nothing was shown." }
        return "Provider unavailable. Check the URL, connection, and API key in Settings."
    }

    private func persistBudget() {
        UserDefaults.standard.set(budget.attempts.map(\.timeIntervalSince1970), forKey: "dispatchTimestamps")
    }
    private func logOutcome(_ outcome: String, id: UUID, started: TimeInterval, result: InferenceResult? = nil) {
        let elapsed = Int((ProcessInfo.processInfo.systemUptime - started) * 1_000)
        logger.info("request=\(id.uuidString, privacy: .public) outcome=\(outcome, privacy: .public) ms=\(elapsed) input_tokens=\(result?.inputTokens ?? 0) output_tokens=\(result?.outputTokens ?? 0)")
    }

    func saveProviderConfiguration(_ value: LocalServerConfiguration, key: String, clearKey: Bool) throws {
        var value = value
        value.apiKey = clearKey ? "" : (key.isEmpty ? try ProviderKeychain.read(value) : key)
        _ = try value.validatedURL()
        guard !value.model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              value.isLoopback || value.model != LocalServerConfiguration.serverDefaultModel else { throw LocalServerError.missingModel }
        if clearKey || !key.isEmpty { try ProviderKeychain.write(value.apiKey, configuration: value) }
        try saveConfiguration(value)
    }
    func saveConfiguration(_ value: LocalServerConfiguration) throws {
        _ = try value.validatedURL()
        guard !value.model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw LocalServerError.missingModel }
        if value != configuration { stop(); configuration = value }
        UserDefaults.standard.set(try JSONEncoder().encode(value), forKey: "localServerConfiguration")
        refreshMenu()
    }
    func discoverModels(_ value: LocalServerConfiguration, overrideKey: String? = nil) async throws -> [String] {
        var value = value
        value.apiKey = try overrideKey ?? ProviderKeychain.read(value)
        return try await client.models(configuration: value)
    }
    @objc func showSettings() {
        if settings == nil { settings = SettingsWindow(controller: self) }
        settings?.refresh(); settings?.showWindow(nil); NSApp.activate(ignoringOtherApps: true)
    }
    @objc func showInsight() {
        if let lastInsight {
            overlay.show(lastInsight, source: lastInsightSource, seconds: lastInsightSeconds)
            overlay.setChatAvailable(chatContext != nil)
            overlay.showConversation(initial: lastInsight.text, turns: chatTurns)
            if !enabled { overlay.setActivity("Observation is off · follow-ups available") }
        } else { overlay.showReady(enabled: enabled) }
    }
    @objc private func connectModelFromMenu() {
        Task { [weak self] in
            guard let self else { return }
            let message = await self.connectLocalModel()
            self.showSettings(); self.settings?.setFeedback(message)
        }
    }
    func connectLocalModel() async -> String {
        if !configuration.isLoopback { return "Provider settings ready. Use Test provider to verify the API key and model." }
        do { try await modelService.checkConnection(configuration); return "Connected to your local server. Start Glance, then select text." }
        catch { return error.localizedDescription }
    }
    @objc func preview() {
        cancelFollowUp(); invalidate(); conversationID = UUID(); chatTurns.removeAll()
        let insight = Insight(type: .NEXT, text: "Check which process already occupies port 3000.")
        chatContext = FollowUpContext(app: "Preview", selection: "Error: listen EADDRINUSE: address already in use :::3000", insight: insight.text)
        lastInsight = insight; lastInsightSource = "Preview"; lastInsightSeconds = nil
        overlay.show(insight, source: "Preview"); overlay.setChatAvailable(true)
    }
    private func clearConversation() {
        cancelFollowUp(); invalidate(); conversationID = UUID()
        chatContext = nil; chatTurns.removeAll(); lastInsight = nil
        lastInsightSource = ""; lastInsightSeconds = nil
        selection.consume() // Do not regenerate the currently selected text after Clear.
        overlay.showReady(enabled: enabled)
        overlay.setActivity(enabled ? "Cleared · select new text for an insight" : "Cleared · observation is off")
    }
    private func cancelFollowUp() {
        let hadPendingReply = chatRequestID != nil
        chatTask?.cancel(); chatTask = nil; chatRequestID = nil
        overlay.setChatBusy(false)
        if hadPendingReply, let chatContext { overlay.showConversation(initial: chatContext.insight, turns: chatTurns) }
        if hadPendingReply && overlay.isChatEngaged { overlay.setActivity("Stopped · edit your question and send again") }
    }
    private func askFollowUp(_ question: String) {
        guard let context = chatContext, chatTask == nil, !testInFlight else { return }
        guard Date() >= backoffUntil else { overlay.setActivity("Local model cooling down · try again shortly"); return }
        guard budget.nextEligible(at: Date()) <= Date() else { overlay.setActivity("Request limit reached · try again shortly"); return }
        let id = UUID(), conversation = conversationID, detail = overlay.detail
        let history = chatTurns
        var partialReply: String?
        chatRequestID = id; overlay.setChatBusy(true)
        overlay.showConversation(initial: context.insight, turns: history, pending: question)
        overlay.setActivity("Chat · thinking locally…")
        chatTask = Task { [weak self] in
            guard let self else { return }
            defer {
                if self.chatRequestID == id {
                    self.chatTask = nil; self.chatRequestID = nil; self.overlay.setChatBusy(false)
                }
            }
            do {
                try await self.modelService.checkConnection(self.configuration)
                guard !Task.isCancelled, self.chatRequestID == id, self.conversationID == conversation else { return }
                guard self.budget.reserve(now: Date()) else {
                    self.overlay.showConversation(initial: context.insight, turns: history)
                    self.overlay.setActivity("Request limit reached · your question is saved"); return
                }
                self.persistBudget()
                let answer = try await self.client.followUp(context: context, turns: history, question: question,
                    detail: detail, configuration: self.configuration, onText: { [weak self] text in
                        guard let self, !Task.isCancelled, self.chatRequestID == id, self.conversationID == conversation else { return }
                        partialReply = text
                        self.overlay.showConversation(initial: context.insight, turns: history, pending: question, partial: text)
                        self.overlay.setActivity("Chat · generating…")
                    })
                guard !Task.isCancelled, self.chatRequestID == id, self.conversationID == conversation else { return }
                self.chatTurns.append(FollowUpTurn(question: question, answer: answer))
                self.chatTurns = Array(self.chatTurns.suffix(FollowUpContract.historyLimit))
                self.overlay.showConversation(initial: context.insight, turns: self.chatTurns)
                self.overlay.clearQuestion(); self.overlay.setActivity("Chat · select new text anytime")
            } catch {
                guard !Task.isCancelled, self.chatRequestID == id, self.conversationID == conversation else { return }
                if case InferenceError.http(let code, let retry) = error, code == 429 {
                    self.backoffUntil = Date().addingTimeInterval(max(60, retry ?? 60))
                }
                self.overlay.showConversation(initial: context.insight, turns: history, pending: question, partial: partialReply ?? "This reply could not be completed. Edit your question and send again.")
                self.overlay.setActivity("Reply incomplete · " + self.localFailureMessage(error))
            }
        }
    }
    @objc private func quit() { stop(preserveIntent: true); NSApp.terminate(nil) }

    func runUISmokeCheck() async -> [String: Any] {
        showSettings()
        let keyBefore = NSApp.keyWindow
        let frontBefore = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let settingsOpened = settings?.window?.isVisible == true
        preview()
        // Measure each UI operation synchronously. Users can legitimately switch
        // apps or close Settings while the persistent card is being observed.
        let keyAfterShow = NSApp.keyWindow
        let frontAfterShow = NSWorkspace.shared.frontmostApplication?.processIdentifier
        try? await Task.sleep(nanoseconds: 9_200_000_000)
        let panel = overlay.panel
        var result: [String: Any] = [
            "settings_visible_when_opened": settingsOpened,
            "overlay_visible": panel?.isVisible == true,
            "overlay_accepts_clicks": panel?.ignoresMouseEvents == false,
            "overlay_persistent_past_old_timeout": panel?.isVisible == true && panel?.alphaValue == 1,
            "close_button_available": overlay.closeButton?.isEnabled == true,
            "overlay_cannot_become_key": panel?.canBecomeKey == false,
            "overlay_cannot_become_main": panel?.canBecomeMain == false,
            "key_window_unchanged_on_show": keyAfterShow === keyBefore,
            "frontmost_app_unchanged_on_show": frontAfterShow == frontBefore,
            "focus_unchanged_during_wait": NSWorkspace.shared.frontmostApplication?.processIdentifier == frontAfterShow,
            "overlay_width": panel?.frame.width ?? 0,
            "overlay_height": panel?.frame.height ?? 0,
            "starts_off": !enabled,
            "screen_recording_allowed": CGPreflightScreenCaptureAccess(),
            "accessibility_allowed": AXIsProcessTrusted(),
            "local_endpoint": configuration.baseURL,
            "local_model": configuration.model
        ]
        let keyBeforeClose = NSApp.keyWindow
        let frontBeforeClose = NSWorkspace.shared.frontmostApplication?.processIdentifier
        overlay.closeButton?.performClick(nil)
        result["close_button_dismisses"] = overlay.panel == nil && panel?.isVisible == false
        result["close_preserves_key_window"] = NSApp.keyWindow === keyBeforeClose
        result["close_preserves_frontmost_app"] = NSWorkspace.shared.frontmostApplication?.processIdentifier == frontBeforeClose
        lastInsight = nil; chatContext = nil; chatTurns.removeAll()
        let keyBeforeReopen = NSApp.keyWindow
        let frontBeforeReopen = NSWorkspace.shared.frontmostApplication?.processIdentifier
        showInsight()
        result["reopen_card_works"] = overlay.panel?.isVisible == true
        result["reopen_preserves_key_window"] = NSApp.keyWindow === keyBeforeReopen
        result["reopen_preserves_frontmost_app"] = NSWorkspace.shared.frontmostApplication?.processIdentifier == frontBeforeReopen
        func labels(in view: NSView) -> [String] {
            (view as? NSTextField).map { [$0.stringValue] } ?? view.subviews.flatMap { labels(in: $0) }
        }
        result["off_card_clearly_labeled"] = overlay.panel?.contentView.map { labels(in: $0).contains("GLANCE · OFF") } == true
        func renderedText(in view: NSView) -> String {
            if let text = view as? NSTextView { return text.string }
            return view.subviews.map { renderedText(in: $0) }.joined(separator: "\n")
        }
        preview()
        let previousAnswer = lastInsight!.text
        streamingInsightID = UUID(); streamingInsightText = "New partial response for a different selection."
        overlay.beginStreamingInsight(source: "Synthetic check")
        overlay.updateStreamingInsight(streamingInsightText)
        showInsightFailure(source: "Synthetic check", message: "Synthetic validation failure")
        let failedText = overlay.panel?.contentView.map { renderedText(in: $0) } ?? ""
        result["failed_stream_keeps_current_text"] = failedText.contains("New partial response for a different selection.") && !failedText.contains(previousAnswer)
        result["failed_stream_clearly_labeled"] = overlay.panel?.contentView.map { labels(in: $0).contains("INCOMPLETE · Synthetic check") } == true
        cancelFollowUp() // No pending chat must not redraw the old conversation.
        result["idle_chat_cancel_preserves_current_card"] = overlay.panel?.contentView.map { renderedText(in: $0) } == failedText
        streamingInsightID = UUID(); streamingInsightText = "Stale preview"
        overlay.beginStreamingInsight(source: "Synthetic check")
        overlay.updateStreamingInsight(streamingInsightText)
        cancelRequest()
        let cancelledText = overlay.panel?.contentView.map { renderedText(in: $0) } ?? ""
        result["cancelled_stream_does_not_restore_old_answer"] = !cancelledText.contains(previousAnswer) && !cancelledText.contains("Stale preview")
        let keychainFixture = LocalServerConfiguration(baseURL: "https://glance-keychain-check.invalid/v1", model: "synthetic")
        do {
            try ProviderKeychain.write("synthetic-keychain-check", configuration: keychainFixture)
            defer { try? ProviderKeychain.write("", configuration: keychainFixture) }
            let stored = try ProviderKeychain.read(keychainFixture)
            let other = try ProviderKeychain.read(LocalServerConfiguration(baseURL: "https://another-glance-check.invalid/v1"))
            result["provider_keychain_round_trip"] = stored == "synthetic-keychain-check" && other.isEmpty
        } catch { result["provider_keychain_round_trip"] = false }
        stop()
        result["off_hides_card_without_toast"] = overlay.panel == nil
        return result
    }

    func testConnection() async -> String {
        guard chatTask == nil else { return "Wait for the follow-up to finish." }
        guard !testInFlight else { return "A connection test is already running." }
        guard !enabled else { return "Stop observing before running the connection test." }
        guard Date() >= backoffUntil else { return "The local server is cooling down. Try again shortly." }
        testInFlight = true
        defer { testInFlight = false; refreshMenu() }
        do { try await modelService.checkConnection(configuration) }
        catch { return error.localizedDescription }
        guard budget.reserve(now: Date()) else { return "Request limit reached. Try again after the cooldown." }
        persistBudget()
        let image = NSImage(size: NSSize(width: 640, height: 120))
        image.lockFocus()
        NSColor.white.setFill(); NSRect(x: 0, y: 0, width: 640, height: 120).fill()
        ("Error: listen EADDRINUSE: address already in use :::3000" as NSString).draw(at: NSPoint(x: 18, y: 48), withAttributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 16, weight: .regular), .foregroundColor: NSColor.black
        ])
        image.unlockFocus()
        guard let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff),
              let jpeg = bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.8]) else { return "Could not create the synthetic test image." }
        do {
            let result = try await client.infer(context: InferenceContext(app: "Glance synthetic test", window: "Sample terminal error",
                selection: "Error: listen EADDRINUSE: address already in use :::3000", jpeg: jpeg, previous: []), configuration: configuration, timeout: 60)
            return "Connected to provider. \(configuration.includeScreenshots ? "Image request" : "Selected-text request") and JSON validation passed. \(result.inputTokens) input / \(result.outputTokens) output tokens."
        } catch {
            if case InferenceError.http(let code, let retry) = error, code == 429 { backoffUntil = Date().addingTimeInterval(max(60, retry ?? 60)) }
            return localFailureMessage(error)
        }
    }

    private func refreshMenu() {
        guard statusItem != nil else { return }
        let symbol = enabled ? "sparkle.magnifyingglass" : "sparkle"
        statusItem.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Glance")
        statusItem.button?.title = enabled ? " On" : ""
        statusItem.button?.toolTip = "Glance — " + statusDetail
        let shortcut = UserDefaults.standard.integer(forKey: "fallbackHotkey") == 1 ? "⌃⌥Space" : "⌃⌥G"
        menuStatus.title = statusDetail
        menuCount.title = "\(hourlyCount)/\(Config.hourLimit) requests in the last hour"
        menuToggle.title = (observationRequested ? "Stop observing  " : "Start observing  ") + shortcut
        guard statusItem.menu == nil else { return }
        let menu = NSMenu()
        menuStatus.isEnabled = false; menu.addItem(menuStatus)
        menuCount.isEnabled = false; menu.addItem(menuCount)
        menu.addItem(.separator())
        menuToggle.target = self; menu.addItem(menuToggle)
        for (title, action) in [("Show insight", #selector(showInsight)), ("Settings…", #selector(showSettings)),
                                 ("Reconnect provider", #selector(connectModelFromMenu))] {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: ""); item.target = self; menu.addItem(item)
        }
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit Glance", action: #selector(quit), keyEquivalent: "q"); quit.target = self; menu.addItem(quit)
        statusItem.menu = menu
    }
}
