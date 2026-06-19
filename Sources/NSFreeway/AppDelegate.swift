import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
	private var statusItem: NSStatusItem!
	
	func applicationDidFinishLaunching(_ notification: Notification) {
		statusItem = NSStatusBar.system.statusItem(
			withLength: NSStatusItem.variableLength
		)

		statusItem.button?.title = ""

		let menu = NSMenu()

		menu.addItem(
			withTitle: "scan windows",
			action: #selector(scanWindows),
			keyEquivalent: ""
		)

		menu.addItem(NSMenuItem.separator())

		menu.addItem(
		    withTitle: "Quit",
		    action: #selector(quit),
		    keyEquivalent: "q"
		)
		
		statusItem.menu = menu
 	}

	@objc private func scanWindows() {
		WindowManager.shared.scan()
	}

	@objc private func quit() {
		NSApplication.shared.terminate(nil)
	}
}