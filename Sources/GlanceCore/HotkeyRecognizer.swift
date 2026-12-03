import Foundation

/// Fn flags also appear on navigation keys; only physical Fn transitions count.
public struct FnTapRecognizer {
    private var down: TimeInterval?
    private var previousTap: TimeInterval?
    private var interrupted = false
    public init() {}

    public mutating func otherKeyEvent() {
        interrupted = true
        previousTap = nil
    }

    public mutating func modifierChanged(keyCode: UInt16, fnPressed: Bool,
                                         otherModifiers: Bool, at time: TimeInterval) -> Bool {
        guard keyCode == 63 else { otherKeyEvent(); return false }
        if fnPressed {
            if down != nil { interrupted = true; return false }
            down = time; interrupted = otherModifiers
            return false
        }
        guard let started = down else { return false }
        down = nil
        let duration = time - started
        guard !interrupted, !otherModifiers, duration >= 0, duration < Config.fnTapDuration else {
            previousTap = nil; return false
        }
        if let last = previousTap, time - last >= 0, time - last <= Config.fnDoubleTapInterval {
            previousTap = nil; return true
        }
        previousTap = time
        return false
    }
}
