import AppKit
import GlanceCore

final class PassivePanel: NSPanel {
    var acceptsChatInput = false
    override var canBecomeKey: Bool { acceptsChatInput }
    override var canBecomeMain: Bool { false }
}

class CardButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class FollowUpField: NSTextField {
    var onEngage: (() -> Void)?
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {
        guard isEnabled else { return }
        onEngage?()
        if let panel = window as? PassivePanel { panel.acceptsChatInput = true; panel.makeKey() }
        super.mouseDown(with: event)
    }
}

@MainActor
final class OverlayPresenter: NSObject, NSWindowDelegate, NSTextFieldDelegate {
    private(set) var panel: PassivePanel?
    private(set) var closeButton: NSButton?
    private(set) var followUpField: FollowUpField?
    private var sendButton: NSButton?
    private(set) var clearButton: NSButton?
    private var chatBusy = false
    private var chatAvailable = false
    private(set) var isChatEngaged = false
    var onSubmit: ((String) -> Void)?
    var onCancelChat: (() -> Void)?
    var onChatEngaged: (() -> Void)?
    var onClear: (() -> Void)?
    private var messageView: NSTextView?
    private var activityLabel: NSTextField?
    private var copyButton: NSButton?
    private var copyText: String?
    var onDetailChange: (() -> Void)?
    var detail: ResponseDetail { ResponseDetail(rawValue: UserDefaults.standard.string(forKey: "responseDetail") ?? "") ?? .direct }
    private var detailButtons: [NSButton] = []
    private var glass: NSVisualEffectView?
    private var tint: NSView?
    private var appearanceWindow: CardAppearanceWindow?
    private var foregroundLabels: [NSTextField] = []
    private var currentTopLeft: NSPoint?
    var onClose: (() -> Void)?

    func show(_ insight: Insight, source: String = "", seconds: Double? = nil) {
        let timing = seconds.map { String(format: " · %.1fs", $0) } ?? ""
        present(title: insight.type.rawValue + (source.isEmpty ? "" : " · " + source), text: insight.text,
                activity: (source.isEmpty ? "Glance" : source) + timing, copy: insight.text)
    }
    func showReady(enabled: Bool = true) {
        present(title: enabled ? "GLANCE · ON" : "GLANCE · OFF",
                text: enabled ? "Select text to get an insight. It stays here until you close it." : "Turn Glance on from the menu bar, then select text for an insight.",
                activity: enabled ? "Ready · × or Esc to close" : "Observation is off · × or Esc to close", copy: nil)
    }
    func showSetupNeeded(_ message: String) {
        present(title: "GLANCE · SETUP", text: message, activity: "Waiting for permission · enable access in System Settings", copy: nil)
    }
    func setActivity(_ text: String) { activityLabel?.stringValue = text }
    func beginStreamingInsight(source: String) {
        present(title: "GLANCE · " + source, text: "", activity: "Generating…", copy: nil)
        clearButton?.isHidden = false
    }
    func showInterruptedInsight(source: String, partial: String, message: String) {
        present(title: "INCOMPLETE · " + source,
                text: partial.isEmpty ? "This response could not be completed. Select the text again to retry." : partial,
                activity: "Incomplete response · " + message, copy: nil)
        clearButton?.isHidden = false
    }
    func updateStreamingInsight(_ text: String) {
        messageView?.string = text
        messageView?.scrollToEndOfDocument(nil)
        setActivity("Generating…")
        applyAppearance()
    }

    private func present(title: String, text: String, activity: String, copy: String?) {
        if let panel { currentTopLeft = NSPoint(x: panel.frame.minX, y: panel.frame.maxY) }
        hide()
        guard let screen = NSScreen.screens.first(where: {
            ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == CGMainDisplayID()
        }) else { return }
        let panel = PassivePanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel, .resizable], backing: .buffered, defer: false)
        panel.minSize = NSSize(width: 340, height: 270)
        panel.level = .floating
        panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = true
        panel.ignoresMouseEvents = false; panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isReleasedWhenClosed = false
        let surface = DraggableCardSurface()
        surface.wantsLayer = true; surface.layer?.cornerRadius = 18; surface.layer?.masksToBounds = true
        surface.layer?.borderWidth = 0.75
        surface.layer?.borderColor = NSColor.systemTeal.withAlphaComponent(0.35).cgColor
        surface.toolTip = "Drag the header to move. Drag any edge or corner to resize."
        let glass = NSVisualEffectView()
        glass.material = .hudWindow; glass.blendingMode = .behindWindow; glass.state = .active
        glass.alphaValue = 0.55; glass.translatesAutoresizingMaskIntoConstraints = false
        surface.addSubview(glass)
        let tint = NSView(); tint.wantsLayer = true; tint.translatesAutoresizingMaskIntoConstraints = false
        surface.addSubview(tint)
        self.glass = glass; self.tint = tint

        let kind = NSTextField(labelWithString: title)
        kind.font = .monospacedSystemFont(ofSize: 10, weight: .medium); kind.textColor = .secondaryLabelColor
        let close = CardButton(image: NSImage(systemSymbolName: "xmark", accessibilityDescription: "Close insight")!, target: self, action: #selector(closeCard))
        close.isBordered = false; close.bezelStyle = .inline; close.focusRingType = .none
        close.toolTip = "Close insight (Esc)"; close.setAccessibilityLabel("Close insight")
        let appearance = CardButton(image: NSImage(systemSymbolName: "slider.horizontal.3", accessibilityDescription: "Card appearance")!, target: self, action: #selector(showAppearance))
        appearance.isBordered = false; appearance.toolTip = "Adjust transparency and background color"
        for button in [appearance, close] {
            button.contentTintColor = .secondaryLabelColor
            button.widthAnchor.constraint(equalToConstant: 26).isActive = true
            button.heightAnchor.constraint(equalToConstant: 26).isActive = true
        }
        let mark = NSImageView(image: NSImage(systemSymbolName: "sparkle", accessibilityDescription: "Glance")!)
        mark.contentTintColor = .systemTeal
        mark.widthAnchor.constraint(equalToConstant: 16).isActive = true
        let grip = NSTextField(labelWithString: "⠿")
        grip.font = .systemFont(ofSize: 15); grip.textColor = .tertiaryLabelColor
        grip.toolTip = "Drag to move"; grip.setAccessibilityLabel("Drag to move card")
        let header = NSStackView(views: [mark, kind, NSView(), grip, appearance, close])
        header.spacing = 7; header.alignment = .centerY
        let message = NSTextView()
        message.isEditable = false; message.isSelectable = true; message.drawsBackground = false
        message.textContainerInset = .zero; message.textContainer?.lineFragmentPadding = 0
        message.isVerticallyResizable = true; message.isHorizontallyResizable = false
        message.autoresizingMask = [.width]; message.textContainer?.widthTracksTextView = true
        message.font = .systemFont(ofSize: 14, weight: .medium)
        let paragraph = NSMutableParagraphStyle(); paragraph.lineSpacing = 3
        message.textStorage?.setAttributedString(NSAttributedString(string: text, attributes: [.font: message.font!, .paragraphStyle: paragraph]))
        let messageScroll = NSScrollView()
        messageScroll.drawsBackground = false; messageScroll.hasVerticalScroller = true
        messageScroll.autohidesScrollers = true; messageScroll.borderType = .noBorder
        messageScroll.documentView = message
        messageScroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
        self.messageView = message
        let activityLabel = NSTextField(wrappingLabelWithString: activity)
        activityLabel.font = .systemFont(ofSize: 11); activityLabel.textColor = .secondaryLabelColor
        let copyButton = CardButton(title: "Copy", target: self, action: #selector(copyInsight))
        copyButton.isBordered = false; copyButton.bezelStyle = .inline; copyButton.focusRingType = .none
        copyButton.image = NSImage(systemSymbolName: "doc.on.doc", accessibilityDescription: nil)
        copyButton.imagePosition = .imageLeading
        copyButton.font = .systemFont(ofSize: 11); copyButton.isHidden = copy == nil
        copyButton.setAccessibilityLabel("Copy insight")
        let footer = NSStackView(views: [activityLabel, NSView(), copyButton]); footer.alignment = .centerY
        detailButtons = ResponseDetail.allCases.enumerated().map { index, mode in
            let button = DetailButton(title: mode.rawValue, target: self, action: #selector(changeDetail(_:)))
            button.tag = index; button.setButtonType(.pushOnPushOff); button.bezelStyle = .rounded
            button.isBordered = false
            button.widthAnchor.constraint(equalToConstant: 68).isActive = true
            button.heightAnchor.constraint(equalToConstant: 28).isActive = true
            button.controlSize = .small; button.font = .systemFont(ofSize: 11)
            button.state = mode == detail ? .on : .off
            button.toolTip = "\(mode.rawValue) detail for new responses"
            return button
        }
        let detailLabel = NSTextField(labelWithString: "DETAIL")
        detailLabel.font = .monospacedSystemFont(ofSize: 9, weight: .medium)
        detailLabel.textColor = .secondaryLabelColor
        let resizeHint = NSImageView(image: NSImage(systemSymbolName: "arrow.up.left.and.arrow.down.right", accessibilityDescription: "Resize from any edge or corner")!)
        resizeHint.contentTintColor = .tertiaryLabelColor
        resizeHint.toolTip = "Drag any edge or corner to resize"
        resizeHint.widthAnchor.constraint(equalToConstant: 12).isActive = true
        let detailRow = NSStackView(views: [detailLabel, NSView()] + detailButtons + [resizeHint])
        detailRow.spacing = 5; detailRow.alignment = .centerY
        let divider = NSBox(); divider.boxType = .separator
        let input = FollowUpField()
        input.placeholderString = "Ask a follow-up…"
        input.setAccessibilityLabel("Follow-up question")
        input.font = .systemFont(ofSize: 13)
        input.bezelStyle = .roundedBezel; input.isEnabled = false
        input.delegate = self; input.target = self; input.action = #selector(submitFollowUp)
        input.onEngage = { [weak self] in self?.engageChat() }
        input.heightAnchor.constraint(equalToConstant: 30).isActive = true
        let send = CardButton(title: "Send", target: self, action: #selector(submitFollowUp))
        send.bezelStyle = .rounded; send.controlSize = .small; send.isEnabled = false
        send.setAccessibilityLabel("Send follow-up")
        let composer = NSStackView(views: [input, send]); composer.spacing = 8
        let live = CardButton(title: "Clear", target: self, action: #selector(clearConversation))
        live.isBordered = false; live.font = .systemFont(ofSize: 11); live.isHidden = true
        footer.addArrangedSubview(live)
        self.followUpField = input; self.sendButton = send; self.clearButton = live
        let stack = NSStackView(views: [header, messageScroll, footer, divider, detailRow, composer])
        stack.orientation = .vertical; stack.alignment = .leading; stack.spacing = 11
        stack.translatesAutoresizingMaskIntoConstraints = false; surface.addSubview(stack)
        NSLayoutConstraint.activate([
            tint.leadingAnchor.constraint(equalTo: surface.leadingAnchor),
            tint.trailingAnchor.constraint(equalTo: surface.trailingAnchor),
            tint.topAnchor.constraint(equalTo: surface.topAnchor),
            tint.bottomAnchor.constraint(equalTo: surface.bottomAnchor),
            glass.leadingAnchor.constraint(equalTo: surface.leadingAnchor),
            glass.trailingAnchor.constraint(equalTo: surface.trailingAnchor),
            glass.topAnchor.constraint(equalTo: surface.topAnchor),
            glass.bottomAnchor.constraint(equalTo: surface.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: surface.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: surface.trailingAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: surface.topAnchor, constant: 10),
            stack.bottomAnchor.constraint(equalTo: surface.bottomAnchor, constant: -14),
            composer.widthAnchor.constraint(equalTo: stack.widthAnchor),
            divider.widthAnchor.constraint(equalTo: stack.widthAnchor),
            detailRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            header.widthAnchor.constraint(equalTo: stack.widthAnchor),
            messageScroll.widthAnchor.constraint(equalTo: stack.widthAnchor),
            footer.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])
        panel.contentView = surface
        let savedSize = UserDefaults.standard.array(forKey: "cardSize") as? [Double]
        let preferredWidth = savedSize?.count == 2 ? max(340, savedSize![0]) : 380
        let measured = (text as NSString).boundingRect(with: NSSize(width: preferredWidth - 48, height: 10000), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: message.font!, .paragraphStyle: paragraph]).height
        let preferredHeight = savedSize?.count == 2 ? max(270, savedSize![1]) : max(270, min(600, measured + 210))
        let saved = UserDefaults.standard.array(forKey: "cardTopLeft") as? [Double]
        let point = currentTopLeft ?? (saved?.count == 2 ? NSPoint(x: saved![0], y: saved![1]) : nil)
        let targetScreen = point.flatMap { p in NSScreen.screens.first { $0.frame.contains(NSPoint(x: p.x + 10, y: p.y - 10)) } } ?? screen
        let frame = targetScreen.visibleFrame
        let width = min(preferredWidth, frame.width)
        let height = min(preferredHeight, frame.height)
        panel.maxSize = frame.size
        let top = point ?? NSPoint(x: frame.maxX - width - 16, y: frame.maxY - 16)
        panel.setFrame(CGRect(x: min(max(top.x, frame.minX), frame.maxX - width),
            y: min(max(top.y - height, frame.minY), frame.maxY - height), width: width, height: height), display: true)
        panel.delegate = self
        foregroundLabels = [kind, activityLabel]
        self.panel = panel; self.closeButton = close; self.activityLabel = activityLabel
        applyAppearance()
        self.copyButton = copyButton; self.copyText = copy
        panel.alphaValue = 0; panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15; panel.animator().alphaValue = 1
        }
        // Insight and ready cards have no dismissal timer.
    }
    func setChatAvailable(_ available: Bool) {
        clearButton?.isHidden = !available
        chatAvailable = available
        followUpField?.isEnabled = available
        followUpField?.placeholderString = available ? "Ask a follow-up…" : "Select text to start a conversation"
        sendButton?.isEnabled = available
    }
    private func engageChat() {
        guard chatAvailable else { return }
        if !isChatEngaged { isChatEngaged = true;  onChatEngaged?() }
    }
    func controlTextDidBeginEditing(_ obj: Notification) { engageChat() }
    @objc private func submitFollowUp() {
        guard chatAvailable else { return }
        if chatBusy { onCancelChat?(); return }
        let question = followUpField?.stringValue.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !question.isEmpty else { return }
        guard question.count <= FollowUpContract.questionLimit else { setActivity("Question limit: 2,000 characters"); return }
        engageChat(); onSubmit?(question)
    }
    @objc private func clearConversation() {
        panel?.makeFirstResponder(nil); panel?.acceptsChatInput = false; panel?.resignKey()
        onClear?()
    }
    func setChatBusy(_ busy: Bool) {
        chatBusy = busy; followUpField?.isEnabled = chatAvailable && !busy
        sendButton?.title = busy ? "Stop" : "Send"
        sendButton?.setAccessibilityLabel(busy ? "Stop follow-up" : "Send follow-up")
    }
    func clearQuestion() { followUpField?.stringValue = "" }
    func showConversation(initial: String, turns: [FollowUpTurn], pending: String? = nil, partial: String? = nil) {
        var transcript = initial
        for turn in turns.suffix(FollowUpContract.historyLimit) {
            transcript += "\n\nYOU\n" + turn.question + "\n\nGLANCE\n" + turn.answer
        }
        if let pending { transcript += "\n\nYOU\n" + pending + (partial.map { "\n\nGLANCE\n" + $0 } ?? "\n\nThinking locally…") }
        messageView?.string = transcript
        messageView?.scrollToEndOfDocument(nil)
        copyText = turns.last?.answer ?? initial; copyButton?.title = "Copy"
        applyAppearance()
    }
    func windowDidResize(_ notification: Notification) {
        guard let panel else { return }
        UserDefaults.standard.set([panel.frame.width, panel.frame.height], forKey: "cardSize")
        windowDidMove(notification)
    }
    func windowDidMove(_ notification: Notification) {
        guard let panel else { return }
        let point = NSPoint(x: panel.frame.minX, y: panel.frame.maxY)
        currentTopLeft = point
        UserDefaults.standard.set([point.x, point.y], forKey: "cardTopLeft")
    }
    private func applyAppearance() {
        let color = CardAppearanceWindow.color
        glass?.alphaValue = color == nil ? CardAppearanceWindow.opacity : 0
        tint?.layer?.backgroundColor = color?.withAlphaComponent(CardAppearanceWindow.opacity).cgColor
        let rgb = color?.usingColorSpace(.sRGB)
        let dark = rgb.map { 0.2126 * $0.redComponent + 0.7152 * $0.greenComponent + 0.0722 * $0.blueComponent < 0.45 }
        panel?.contentView?.appearance = dark.map { NSAppearance(named: $0 ? .darkAqua : .aqua)! }
        messageView?.textColor = color == nil ? .labelColor : (dark == true ? .white : .black)
        for (_, label) in foregroundLabels.enumerated() {
            let foreground: NSColor = color == nil ? .labelColor : (dark == true ? .white : .black)
            label.textColor = foreground.withAlphaComponent(0.66)
        }
    }
    @objc private func showAppearance() {
        if appearanceWindow == nil {
            appearanceWindow = CardAppearanceWindow()
            appearanceWindow?.onChange = { [weak self] in self?.applyAppearance() }
        }
        appearanceWindow?.showWindow(nil); appearanceWindow?.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    @objc private func changeDetail(_ sender: NSButton) {
        let mode = ResponseDetail.allCases[sender.tag]
        UserDefaults.standard.set(mode.rawValue, forKey: "responseDetail")
        for button in detailButtons { button.state = button === sender ? .on : .off }
        onDetailChange?()
    }
    @objc private func closeCard() { if let onClose { onClose() } else { hide() } }
    @objc private func copyInsight() {
        guard let copyText else { return }
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(copyText, forType: .string)
        copyButton?.title = "Copied"
    }
    func hide() {
        panel?.orderOut(nil); panel = nil; closeButton = nil
        activityLabel = nil; copyButton = nil; copyText = nil
        followUpField = nil; sendButton = nil; clearButton = nil
        chatAvailable = false; chatBusy = false; isChatEngaged = false
    }
}

@MainActor
final class SettingsWindow: NSWindowController {
    private let endpoint = NSTextField()
    private let model = NSComboBox()
    private let apiKey = NSSecureTextField()
    private let clearKey = NSButton(checkboxWithTitle: "Remove saved key for this URL", target: nil, action: nil)
    private let screenshots = NSButton(checkboxWithTitle: "Include screenshot context (requires image support)", target: nil, action: nil)
    private let status = NSTextField(wrappingLabelWithString: "")
    private let feedback = NSTextField(wrappingLabelWithString: "")
    private let testButton = CardButton(title: "Test provider", target: nil, action: nil)
    private let discoverButton = CardButton(title: "Discover models", target: nil, action: nil)
    private let startButton = CardButton(title: "Start observing", target: nil, action: nil)
    weak var controller: AgentController?

    init(controller: AgentController) {
        self.controller = controller
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 610, height: 820),
            styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "Glance Settings"; window.isReleasedWhenClosed = false
        super.init(window: window)
        let title = label("A little insight, at the right moment.")
        title.font = .systemFont(ofSize: 24, weight: .semibold)
        let intro = label("Select text for an insight, then ask follow-ups in the movable card. Response detail and appearance are adjustable. Glance remembers whether observation was on when you quit.")
        let local = label("Selected text and window titles are sent to your configured provider. Screenshots are also sent when enabled. Remote providers may charge for requests and apply their own data policies.")
        endpoint.stringValue = controller.configuration.baseURL
        endpoint.placeholderString = "https://openrouter.ai/api/v1 or http://127.0.0.1:8000/v1"
        endpoint.setAccessibilityLabel("Provider API base URL")
        endpoint.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        model.stringValue = controller.configuration.model
        screenshots.state = controller.configuration.includeScreenshots ? .on : .off
        model.placeholderString = "Provider model ID; default_model for local MLX-LM"
        model.setAccessibilityLabel("Local model")
        model.isEditable = true; model.completes = true
        apiKey.placeholderString = "API key (leave blank to keep the key saved for this URL)"
        apiKey.setAccessibilityLabel("Provider API key")
        discoverButton.target = self; discoverButton.action = #selector(discover)
        let save = CardButton(title: "Save provider settings", target: self, action: #selector(save))
        let serverActions = NSStackView(views: [discoverButton, save]); serverActions.spacing = 8
        let help = label("OpenRouter: https://openrouter.ai/api/v1 and the model ID from its catalog. Keys are stored in macOS Keychain per URL. HTTP is allowed only for localhost. Glance never launches a model server.")
        help.font = .systemFont(ofSize: 11); help.textColor = .secondaryLabelColor
        let shortcut = NSPopUpButton()
        shortcut.addItems(withTitles: ["Control–Option–G", "Control–Option–Space"])
        shortcut.selectItem(at: UserDefaults.standard.integer(forKey: "fallbackHotkey"))
        shortcut.target = self; shortcut.action = #selector(changeShortcut(_:))
        shortcut.setAccessibilityLabel("Fallback toggle shortcut")
        let shortcutRow = NSStackView(views: [label("Fallback shortcut"), shortcut]); shortcutRow.spacing = 12
        let keys = label("Double-tap Fn to toggle. × or Esc closes the card. Show insight in the menu bar reopens it.")
        keys.font = .systemFont(ofSize: 11); keys.textColor = .secondaryLabelColor
        let screen = CardButton(title: "Enable Screen Recording…", target: self, action: #selector(screenPermission))
        let accessibility = CardButton(title: "Enable Accessibility…", target: self, action: #selector(axPermission))
        let permissionRow = NSStackView(views: [screen, accessibility]); permissionRow.spacing = 8
        status.font = .systemFont(ofSize: 12); status.textColor = .secondaryLabelColor
        testButton.target = self; testButton.action = #selector(testConnection)
        startButton.target = self; startButton.action = #selector(start)
        let preview = CardButton(title: "Preview overlay", target: self, action: #selector(previewOverlay))
        let server = CardButton(title: "Reconnect provider", target: self, action: #selector(connectLocalModel))
        let actions = NSStackView(views: [startButton, preview, server]); actions.spacing = 8
        let testRow = NSStackView(views: [testButton]); testRow.spacing = 8
        feedback.font = .systemFont(ofSize: 12); feedback.textColor = .secondaryLabelColor
        let stack = NSStackView(views: [title, intro, local, section("Model provider"), endpoint,
            model, apiKey, clearKey, screenshots, serverActions, help, shortcutRow, keys, section("macOS permissions"),
            permissionRow, status, actions, testRow, feedback])
        stack.orientation = .vertical; stack.alignment = .leading; stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        let root = NSView(); window.contentView = root; root.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -28),
            stack.topAnchor.constraint(equalTo: root.topAnchor, constant: 28),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: root.bottomAnchor, constant: -24)
        ])
        for view in [intro, local, help, keys, endpoint, model, apiKey, status, feedback] {
            view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        window.center(); refresh()
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
    private func label(_ text: String) -> NSTextField {
        let label = NSTextField(wrappingLabelWithString: text); label.font = .systemFont(ofSize: 13); return label
    }
    private func section(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text); label.font = .systemFont(ofSize: 13, weight: .semibold); return label
    }
    private var form: LocalServerConfiguration {
        LocalServerConfiguration(baseURL: endpoint.stringValue.trimmingCharacters(in: .whitespacesAndNewlines),
            model: model.stringValue.trimmingCharacters(in: .whitespacesAndNewlines), includeScreenshots: screenshots.state == .on)
    }
    func refresh() {
        guard let controller else { return }
        status.stringValue = "Screen Recording: \(!controller.configuration.includeScreenshots ? "not required" : (CGPreflightScreenCaptureAccess() ? "allowed" : "needed"))  ·  Accessibility: \(AXIsProcessTrusted() ? "allowed" : "needed")\n\(controller.statusDetail)  ·  \(controller.hourlyCount)/\(Config.hourLimit) requests this hour"
        startButton.title = controller.observationRequested ? "Stop observing" : "Start observing"
    }
    func setFeedback(_ text: String) { feedback.stringValue = text; refresh() }
    private func persistForm() throws {
        try controller?.saveProviderConfiguration(form, key: apiKey.stringValue.trimmingCharacters(in: .whitespacesAndNewlines), clearKey: clearKey.state == .on)
        apiKey.stringValue = ""; clearKey.state = .off
    }
    @objc private func save() {
        do { try persistForm(); setFeedback("Provider settings saved. API keys are stored in macOS Keychain.") }
        catch { setFeedback(error.localizedDescription) }
    }
    @objc private func discover() {
        guard let controller else { return }
        let config = form
        let enteredKey: String? = clearKey.state == .on ? "" : (apiKey.stringValue.isEmpty ? nil : apiKey.stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
        do { _ = try config.validatedURL() } catch { setFeedback(error.localizedDescription); return }
        discoverButton.isEnabled = false
        setFeedback("Finding provider models…")
        Task { [weak self] in
            defer { self?.discoverButton.isEnabled = true }
            do {
                let ids = try await controller.discoverModels(config, overrideKey: enteredKey)
                guard let self else { return }
                self.model.removeAllItems(); self.model.addItems(withObjectValues: Array(Set((config.isLoopback ? [LocalServerConfiguration.serverDefaultModel] : []) + ids)).sorted())
                self.model.stringValue = (config.isLoopback && config.model == LocalServerConfiguration.serverDefaultModel) || ids.contains(config.model) ? config.model : ids[0]
                try self.persistForm()
                self.setFeedback("Found \(ids.count) model(s). Test the selected input mode before observing.")
            } catch { self?.setFeedback((error as? LocalizedError)?.errorDescription ?? "Local server unavailable. Start it, then discover models again.") }
        }
    }
    @objc private func changeShortcut(_ sender: NSPopUpButton) {
        UserDefaults.standard.set(sender.indexOfSelectedItem, forKey: "fallbackHotkey")
        setFeedback("Fallback shortcut updated. Fn double-tap also remains available.")
    }
    @objc private func screenPermission() {
        if CGPreflightScreenCaptureAccess() { openPrivacy("Privacy_ScreenCapture") }
        else {
            CGRequestScreenCaptureAccess()
            setFeedback("Allow Glance in Screen Recording. If macOS asks, quit and reopen Glance afterward.")
        }
        refresh()
    }
    @objc private func axPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        if AXIsProcessTrustedWithOptions(options) { openPrivacy("Privacy_Accessibility") }
        setFeedback("Enable Glance in Accessibility. If you already pressed Start, observation resumes when access becomes available.")
    }
    private func openPrivacy(_ pane: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?" + pane) { NSWorkspace.shared.open(url) }
    }
    @objc private func connectLocalModel() {
        guard let controller else { return }
        do { try persistForm() } catch { setFeedback(error.localizedDescription); return }
        setFeedback("Connecting to your configured provider…")
        Task { [weak self] in self?.setFeedback(await controller.connectLocalModel()) }
    }
    @objc private func previewOverlay() { controller?.preview() }
    @objc private func start() {
        guard let controller else { return }
        if controller.observationRequested { controller.stop() }
        else {
            do { try persistForm() } catch { setFeedback(error.localizedDescription); return }
            controller.start(); if controller.enabled { window?.orderOut(nil) }
        }
        refresh()
    }
    @objc private func testConnection() {
        guard let controller else { return }
        do { try persistForm() } catch { setFeedback(error.localizedDescription); return }
        testButton.isEnabled = false
        setFeedback("Testing the selected input mode with a synthetic example. Your screen is not captured.")
        Task { [weak self] in
            let message = await controller.testConnection()
            self?.testButton.isEnabled = true; self?.setFeedback(message)
        }
    }
}
