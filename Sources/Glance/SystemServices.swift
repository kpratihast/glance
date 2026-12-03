import AppKit
import ApplicationServices
import ScreenCaptureKit
import GlanceCore

enum LocalError: Error, LocalizedError {
    case captureUnavailable, imageEncoding
    var errorDescription: String? {
        switch self {
        case .captureUnavailable: return "Screen capture is unavailable. Check Screen Recording permission."
        case .imageEncoding: return "The screenshot could not be encoded."
        }
    }
}

struct SourceSnapshot {
    let pid: pid_t
    let appName: String
    let windowID: String
    let elementID: String
    let title: String
    let selection: String?
    let range: String
    let windowBounds: CGRect?
    let secure: Bool

    var identity: String { "\(pid):\(windowID)" }
    var selectionFingerprint: String? {
        guard !secure, let selection, selection.trimmingCharacters(in: .whitespacesAndNewlines).count >= 3 else { return nil }
        return identity + ":" + elementID + ":" + range + ":" + selection
    }
    var onPrimaryDisplay: Bool {
        guard let windowBounds else { return false }
        let primary = CGDisplayBounds(CGMainDisplayID())
        let intersection = primary.intersection(windowBounds)
        return !intersection.isNull && intersection.width * intersection.height >= windowBounds.width * windowBounds.height * 0.5
    }
}

// All AX references and mutable identity state are confined to the serial queue.
final class AXReader: @unchecked Sendable {
    private let queue = DispatchQueue(label: "dev.glance.ax", qos: .utility)
    private var lastWindow: AXUIElement?
    private var lastElement: AXUIElement?
    private var windowID = UUID().uuidString
    private var elementID = UUID().uuidString
    private var enabledElectronApps = Set<pid_t>()

    func read(pid: pid_t, appName: String) async -> SourceSnapshot {
        await withCheckedContinuation { continuation in
            queue.async { [self] in
                let root = AXUIElementCreateSystemWide()
                AXUIElementSetMessagingTimeout(root, 0.15)
                let app = AXUIElementCreateApplication(pid)
                if !enabledElectronApps.contains(pid),
                   let identifier = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier,
                   ["com.microsoft.VSCode", "com.microsoft.VSCodeInsiders", "com.todesktop.230313mzl4w4u92"].contains(identifier) {
                    AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
                    enabledElectronApps.insert(pid)
                }
                func attr(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
                    var value: CFTypeRef?
                    guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
                    return value
                }
                let focused = attr(app, kAXFocusedUIElementAttribute) as! AXUIElement?
                let window = attr(app, kAXFocusedWindowAttribute) as! AXUIElement?
                if let window {
                    if lastWindow == nil || !CFEqual(window, lastWindow!) { windowID = UUID().uuidString }
                } else { windowID = "unavailable" }
                if let focused {
                    if lastElement == nil || !CFEqual(focused, lastElement!) { elementID = UUID().uuidString }
                } else { elementID = "unavailable" }
                lastWindow = window; lastElement = focused
                let selected = focused.flatMap { attr($0, kAXSelectedTextAttribute) as? String }
                let secure = focused.flatMap { attr($0, kAXSubroleAttribute) as? String } == "AXSecureTextField"
                var selectedRange = ""
                if let focused, let value = attr(focused, kAXSelectedTextRangeAttribute), CFGetTypeID(value) == AXValueGetTypeID() {
                    var range = CFRange()
                    if AXValueGetValue(value as! AXValue, .cfRange, &range) { selectedRange = "\(range.location):\(range.length)" }
                }
                var bounds: CGRect?
                if let window, let position = attr(window, kAXPositionAttribute), let size = attr(window, kAXSizeAttribute),
                   CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID() {
                    var p = CGPoint.zero; var s = CGSize.zero
                    if AXValueGetValue(position as! AXValue, .cgPoint, &p), AXValueGetValue(size as! AXValue, .cgSize, &s), s.width > 0, s.height > 0 {
                        bounds = CGRect(origin: p, size: s)
                    }
                }
                continuation.resume(returning: SourceSnapshot(pid: pid, appName: appName, windowID: windowID,
                    elementID: elementID, title: window.flatMap { attr($0, kAXTitleAttribute) as? String } ?? "",
                    selection: selected, range: selectedRange, windowBounds: bounds, secure: secure))
            }
        }
    }
}

struct CapturedFrame {
    let signature: VisualSignature
    let jpeg: Data?
    let width: Int
    let height: Int
}

actor ScreenSampler {
    private var cached: (time: TimeInterval, display: SCDisplay, filter: SCContentFilter)?
    func capture(includeJPEG: Bool, region: CGRect?) async throws -> CapturedFrame {
        guard CGPreflightScreenCaptureAccess() else { throw LocalError.captureUnavailable }
        let display: SCDisplay, filter: SCContentFilter
        let now = ProcessInfo.processInfo.systemUptime
        if let cached, now - cached.time < 2, cached.display.displayID == CGMainDisplayID() {
            display = cached.display; filter = cached.filter
        } else {
            let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
            guard let primary = content.displays.first(where: { $0.displayID == CGMainDisplayID() }) else { throw LocalError.captureUnavailable }
            display = primary
            let own = content.applications.filter { $0.processID == ProcessInfo.processInfo.processIdentifier }
            if !own.isEmpty {
                filter = SCContentFilter(display: display, excludingApplications: own, exceptingWindows: [])
                cached = (now, display, filter)
            } else {
                filter = SCContentFilter(display: display, excludingWindows: content.windows.filter {
                    $0.owningApplication?.processID == ProcessInfo.processInfo.processIdentifier
                })
            }
        }
        let bounds = CGDisplayBounds(display.displayID)
        let focused = (region ?? bounds).intersection(bounds)
        guard !focused.isNull, focused.width > 0, focused.height > 0 else { throw LocalError.captureUnavailable }
        let config = SCStreamConfiguration()
        let edge = includeJPEG ? Config.screenshotLongEdge : Config.sampleLongEdge
        let ratio = Double(focused.width) / Double(focused.height)
        config.sourceRect = CGRect(x: focused.minX - bounds.minX, y: focused.minY - bounds.minY,
                                   width: focused.width, height: focused.height)
        config.width = ratio >= 1 ? edge : max(1, Int(Double(edge) * ratio))
        config.height = ratio >= 1 ? max(1, Int(Double(edge) / ratio)) : edge
        config.showsCursor = false
        config.capturesAudio = false
        let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        try Task.checkCancellation()
        let signature = try Self.signature(image)
        var jpeg: Data?
        if includeJPEG {
            jpeg = NSBitmapImageRep(cgImage: image).representation(using: .jpeg, properties: [.compressionFactor: 0.75])
            guard jpeg != nil else { throw LocalError.imageEncoding }
        }
        return CapturedFrame(signature: signature, jpeg: jpeg, width: image.width, height: image.height)
    }

    private static func signature(_ image: CGImage) throws -> VisualSignature {
        var bytes = [UInt8](repeating: 0, count: 128 * 128)
        let success = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: 128, height: 128,
                bitsPerComponent: 8, bytesPerRow: 128, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0) else { return false }
            context.interpolationQuality = .low
            context.draw(image, in: CGRect(x: 0, y: 0, width: 128, height: 128))
            return true
        }
        guard success else { throw LocalError.imageEncoding }
        return VisualSignature(pixels: bytes)
    }
}

@MainActor
final class HotkeyService {
    var toggle: (() -> Void)?
    var dismiss: (() -> Void)?
    private var monitors: [Any] = []
    private var fn = FnTapRecognizer()

    func start() {
        stop()
        let mask: NSEvent.EventTypeMask = [.flagsChanged, .keyDown, .keyUp]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] event in
            MainActor.assumeIsolated { _ = self?.handle(event) }
        }) { monitors.append(global) }
        if let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] event in
            let consumed = MainActor.assumeIsolated { self?.handle(event) ?? false }
            return consumed ? nil : event
        }) { monitors.append(local) }
    }
    func stop() { monitors.forEach(NSEvent.removeMonitor); monitors.removeAll(); fn = FnTapRecognizer() }

    private func handle(_ event: NSEvent) -> Bool {
        var consumed = false
        if event.type == .keyDown {
            if event.keyCode == 53 { dismiss?() }
            let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
            let useSpace = UserDefaults.standard.integer(forKey: "fallbackHotkey") == 1
            let fallbackCode: UInt16 = useSpace ? 49 : 5
            if event.keyCode == fallbackCode && flags == [.control, .option] && !event.isARepeat { toggle?(); consumed = true }
        }
        if event.type == .keyDown || event.type == .keyUp { fn.otherKeyEvent() }
        guard event.type == .flagsChanged else { return consumed }
        if fn.modifierChanged(keyCode: event.keyCode, fnPressed: event.modifierFlags.contains(.function),
            otherModifiers: !event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty,
            at: event.timestamp) { toggle?() }
        return consumed
    }
}
