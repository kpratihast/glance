import Foundation
import GlanceCore

final class HotkeyTests: CheckSuite {
    func testTwoIsolatedFnTapsToggleOnce() {
        var fn = FnTapRecognizer()
        expectFalse(fn.modifierChanged(keyCode: 63, fnPressed: true, otherModifiers: false, at: 0))
        expectFalse(fn.modifierChanged(keyCode: 63, fnPressed: false, otherModifiers: false, at: 0.1))
        expectFalse(fn.modifierChanged(keyCode: 63, fnPressed: true, otherModifiers: false, at: 0.2))
        expect(fn.modifierChanged(keyCode: 63, fnPressed: false, otherModifiers: false, at: 0.3))
        expectFalse(fn.modifierChanged(keyCode: 63, fnPressed: false, otherModifiers: false, at: 0.31))
    }
    func testNavigationFlagsAndHeldFnDoNotCountAsTaps() {
        var fn = FnTapRecognizer()
        expectFalse(fn.modifierChanged(keyCode: 123, fnPressed: true, otherModifiers: false, at: 0))
        expectFalse(fn.modifierChanged(keyCode: 123, fnPressed: false, otherModifiers: false, at: 0.1))
        expectFalse(fn.modifierChanged(keyCode: 63, fnPressed: true, otherModifiers: false, at: 0.2))
        expectFalse(fn.modifierChanged(keyCode: 63, fnPressed: false, otherModifiers: false, at: 1))
        expectFalse(fn.modifierChanged(keyCode: 63, fnPressed: true, otherModifiers: false, at: 1.1))
        expectFalse(fn.modifierChanged(keyCode: 63, fnPressed: false, otherModifiers: false, at: 1.2))
    }
    func testOtherKeysAndModifiersBetweenTapsResetTheSequence() {
        var fn = FnTapRecognizer()
        _ = fn.modifierChanged(keyCode: 63, fnPressed: true, otherModifiers: false, at: 0)
        _ = fn.modifierChanged(keyCode: 63, fnPressed: false, otherModifiers: false, at: 0.1)
        _ = fn.modifierChanged(keyCode: 56, fnPressed: false, otherModifiers: true, at: 0.15)
        _ = fn.modifierChanged(keyCode: 56, fnPressed: false, otherModifiers: false, at: 0.16)
        _ = fn.modifierChanged(keyCode: 63, fnPressed: true, otherModifiers: false, at: 0.2)
        expectFalse(fn.modifierChanged(keyCode: 63, fnPressed: false, otherModifiers: false, at: 0.3))
        _ = fn.modifierChanged(keyCode: 63, fnPressed: true, otherModifiers: false, at: 0.35)
        fn.otherKeyEvent()
        expectFalse(fn.modifierChanged(keyCode: 63, fnPressed: false, otherModifiers: false, at: 0.4))
    }
    func testTapOutsideDoubleTapWindowDoesNotToggle() {
        var fn = FnTapRecognizer()
        _ = fn.modifierChanged(keyCode: 63, fnPressed: true, otherModifiers: false, at: 0)
        _ = fn.modifierChanged(keyCode: 63, fnPressed: false, otherModifiers: false, at: 0.1)
        _ = fn.modifierChanged(keyCode: 63, fnPressed: true, otherModifiers: false, at: 1)
        expectFalse(fn.modifierChanged(keyCode: 63, fnPressed: false, otherModifiers: false, at: 1.1))
    }
}
