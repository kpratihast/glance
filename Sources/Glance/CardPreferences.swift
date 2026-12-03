import AppKit

final class DraggableCardSurface: NSView {
    override var mouseDownCanMoveWindow: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    private func edges(_ point: NSPoint) -> (Bool, Bool, Bool, Bool) {
        let corner = point.x > bounds.maxX - 28 && point.y < 28
        return (point.x < 8, point.x > bounds.maxX - 8 || corner,
                point.y < 8 || corner, point.y > bounds.maxY - 8)
    }
    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        let e = edges(local)
        if bounds.contains(local) && (e.0 || e.1 || e.2 || e.3) { return self }
        return super.hitTest(point)
    }
    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(NSRect(x: 0, y: 8, width: 8, height: bounds.height - 16), cursor: .resizeLeftRight)
        addCursorRect(NSRect(x: bounds.width - 8, y: 8, width: 8, height: bounds.height - 16), cursor: .resizeLeftRight)
        addCursorRect(NSRect(x: 8, y: 0, width: bounds.width - 16, height: 8), cursor: .resizeUpDown)
        addCursorRect(NSRect(x: 8, y: bounds.height - 8, width: bounds.width - 16, height: 8), cursor: .resizeUpDown)
        addCursorRect(NSRect(x: bounds.width - 28, y: 0, width: 28, height: 28), cursor: .crosshair)
    }
    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        let e = edges(convert(event.locationInWindow, from: nil))
        guard e.0 || e.1 || e.2 || e.3 else { window.performDrag(with: event); return }
        let original = window.frame
        let start = window.convertPoint(toScreen: event.locationInWindow)
        while let next = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            if next.type == .leftMouseUp { break }
            let point = window.convertPoint(toScreen: next.locationInWindow)
            let dx = point.x - start.x, dy = point.y - start.y
            let width = min(window.maxSize.width, max(window.minSize.width, original.width + (e.1 ? dx : e.0 ? -dx : 0)))
            let height = min(window.maxSize.height, max(window.minSize.height, original.height + (e.3 ? dy : e.2 ? -dy : 0)))
            window.setFrame(NSRect(x: e.0 ? original.maxX - width : original.minX,
                y: e.2 ? original.maxY - height : original.minY, width: width, height: height), display: true)
            window.invalidateCursorRects(for: self)
        }
    }
}

@MainActor
final class CardAppearanceWindow: NSWindowController {
    var onChange: (() -> Void)?
    private let opacity = NSSlider(value: 55, minValue: 10, maxValue: 100, target: nil, action: nil)
    private let value = NSTextField(labelWithString: "")
    private let color = NSColorWell()
    static var opacity: Double {
        UserDefaults.standard.object(forKey: "cardOpacity") == nil ? 0.55 : min(1, max(0.1, UserDefaults.standard.double(forKey: "cardOpacity")))
    }
    static var color: NSColor? {
        guard let rgb = UserDefaults.standard.array(forKey: "cardColor") as? [Double], rgb.count == 3 else { return nil }
        return NSColor(srgbRed: rgb[0], green: rgb[1], blue: rgb[2], alpha: 1)
    }
    init() {
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 360, height: 190), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "Card appearance"; window.isReleasedWhenClosed = false
        super.init(window: window)
        opacity.doubleValue = Self.opacity * 100
        opacity.target = self; opacity.action = #selector(updateOpacity); opacity.isContinuous = true
        opacity.setAccessibilityLabel("Background opacity")
        color.color = Self.color ?? .windowBackgroundColor
        color.target = self; color.action = #selector(updateColor)
        color.setAccessibilityLabel("Background color")
        let reset = NSButton(title: "Use system appearance", target: self, action: #selector(reset))
        let row = NSStackView(views: [NSTextField(labelWithString: "Background color"), color, reset]); row.spacing = 8
        let slider = NSStackView(views: [opacity, value]); slider.spacing = 8
        let help = NSTextField(wrappingLabelWithString: "Lower opacity makes the background more transparent. Text stays readable. Changes are saved automatically.")
        help.font = .systemFont(ofSize: 12)
        let stack = NSStackView(views: [NSTextField(labelWithString: "Background opacity"), slider, row, help])
        stack.orientation = .vertical; stack.alignment = .leading; stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        window.contentView?.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: window.contentView!.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: window.contentView!.trailingAnchor, constant: -20),
            stack.topAnchor.constraint(equalTo: window.contentView!.topAnchor, constant: 20),
            slider.widthAnchor.constraint(equalTo: stack.widthAnchor),
            help.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])
        refreshValue(); window.center()
    }
    required init?(coder: NSCoder) { fatalError() }
    private func refreshValue() { value.stringValue = "\(Int(opacity.doubleValue))%" }
    @objc private func updateOpacity() {
        UserDefaults.standard.set(opacity.doubleValue / 100, forKey: "cardOpacity")
        refreshValue(); onChange?()
    }
    @objc private func updateColor() {
        guard let rgb = color.color.usingColorSpace(.sRGB) else { return }
        UserDefaults.standard.set([rgb.redComponent, rgb.greenComponent, rgb.blueComponent], forKey: "cardColor")
        onChange?()
    }
    @objc private func reset() {
        UserDefaults.standard.removeObject(forKey: "cardColor")
        color.color = .windowBackgroundColor; onChange?()
    }
}
