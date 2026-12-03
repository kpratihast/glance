import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var controller: AgentController?
    func applicationDidFinishLaunching(_ notification: Notification) {
        installMenus()
        let controller = AgentController(); self.controller = controller; controller.launch()
        if CommandLine.arguments.contains("--smoke-test") {
            Task {
                let result = await controller.runUISmokeCheck()
                if let data = try? JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys]),
                   let json = String(data: data, encoding: .utf8) { print(json) }
                let required = ["provider_keychain_round_trip", "failed_stream_keeps_current_text", "failed_stream_clearly_labeled",
                                "idle_chat_cancel_preserves_current_card", "cancelled_stream_does_not_restore_old_answer",
                                "overlay_persistent_past_old_timeout", "close_button_dismisses", "close_preserves_key_window",
                                "close_preserves_frontmost_app", "reopen_card_works", "off_hides_card_without_toast", "off_card_clearly_labeled",
                                "key_window_unchanged_on_show", "frontmost_app_unchanged_on_show", "reopen_preserves_key_window", "reopen_preserves_frontmost_app"]
                if required.contains(where: { result[$0] as? Bool != true }) { exit(1) }
                NSApp.terminate(nil)
            }
        } else if CommandLine.arguments.contains("--connection-test") {
            Task {
                let message = await controller.testConnection()
                print(message)
                if !message.hasPrefix("Connected to provider.") { exit(1) }
                NSApp.terminate(nil)
            }
        }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        controller?.showSettings(); return true
    }
    private func installMenus() {
        let main = NSMenu()
        let appItem = NSMenuItem(); main.addItem(appItem)
        let appMenu = NSMenu(title: "Glance")
        appMenu.addItem(withTitle: "Quit Glance", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        let editItem = NSMenuItem(); main.addItem(editItem)
        let edit = NSMenu(title: "Edit")
        for (title, action, key) in [("Cut", "cut:", "x"), ("Copy", "copy:", "c"),
                                     ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a")] {
            edit.addItem(withTitle: title, action: Selector(action), keyEquivalent: key)
        }
        editItem.submenu = edit
        NSApp.mainMenu = main
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
