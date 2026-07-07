import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
	private var statusItem: NSStatusItem!
	private let settings = Settings.shared
	private let windowManager = WindowManager.shared
	
	func applicationDidFinishLaunching(_ notification: Notification) {
		log("NSFreeway starting")
		settings.registerDefaults()
		setupStatusBar()
		checkAccessibilityStatus()
		
		if !windowManager.checkAccessibilityPermissions() {
			log("Requesting accessibility permissions on startup")
			windowManager.requestAccessibilityPermissions()
		}
		
		if settings.enableAccessibilityMonitoring {
			windowManager.startMonitoring()
		}
		
		log("NSFreeway startup complete")
	}
	
	func applicationWillTerminate(_ notification: Notification) {
		log("NSFreeway terminating")
		windowManager.stopMonitoring()
	}
	
	
	private func setupStatusBar() {
		statusItem = NSStatusBar.system.statusItem(
			withLength: NSStatusItem.variableLength
		)
		
		if let button = statusItem.button {
			button.image = NSImage(systemSymbolName: "trafficlight", accessibilityDescription: "NSFreeway")
			button.toolTip = "NSFreeway"
		}
		
		updateMenu()
	}
	
	private func updateMenu() {
		let menu = NSMenu()
		
		let accessibilityStatus = windowManager.checkAccessibilityPermissions()
		let statusTitle = accessibilityStatus ? "✓ Accessibility Enabled" : "✗ Accessibility Disabled"
		let statusItem = NSMenuItem(title: statusTitle, action: nil, keyEquivalent: "")
		statusItem.isEnabled = false
		menu.addItem(statusItem)
		
		menu.addItem(NSMenuItem.separator())
		menu.addItem(withTitle: "Scan Windows", action: #selector(scanWindows), keyEquivalent: "s")
		menu.addItem(withTitle: "Request Accessibility Permissions", action: #selector(requestPermissions), keyEquivalent: "")
		
		menu.addItem(NSMenuItem.separator())
		
		let monitoringTitle = settings.enableAccessibilityMonitoring ? "Disable Monitoring" : "Enable Monitoring"
		menu.addItem(withTitle: monitoringTitle, action: #selector(toggleMonitoring), keyEquivalent: "m")
		
		let trafficLightsTitle = settings.hideTrafficLights ? "Show Traffic Lights" : "Hide Traffic Lights"
		menu.addItem(withTitle: trafficLightsTitle, action: #selector(toggleTrafficLights), keyEquivalent: "t")
		
		menu.addItem(NSMenuItem.separator())
		
		let debugTitle = settings.enableDebugLogging ? "Disable Debug Logging" : "Enable Debug Logging"
		menu.addItem(withTitle: debugTitle, action: #selector(toggleDebugLogging), keyEquivalent: "")
		
		menu.addItem(NSMenuItem.separator())
		menu.addItem(withTitle: "Quit NSFreeway", action: #selector(quit), keyEquivalent: "q")
		
		statusItem.menu = menu
	}
	
	
	private func checkAccessibilityStatus() {
		let hasPermissions = windowManager.checkAccessibilityPermissions()
		
		if !hasPermissions {
			log("Accessibility permissions not granted, will request on first scan")
		}
	}
	
	
	@objc private func scanWindows() {
		log("Manual scan triggered")
		windowManager.scan()
		log("Reapplied traffic light hiding")
		updateMenu()
	}
	
	@objc private func requestPermissions() {
		log("Requesting accessibility permissions")
		windowManager.requestAccessibilityPermissions()
		DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
			self?.updateMenu()
		}
	}
	
	@objc private func toggleMonitoring() {
		settings.enableAccessibilityMonitoring.toggle()
		
		if settings.enableAccessibilityMonitoring {
			windowManager.startMonitoring()
			log("Window monitoring enabled")
		} else {
			windowManager.stopMonitoring()
			log("Window monitoring disabled")
		}
		
		updateMenu()
	}
	
	@objc private func toggleTrafficLights() {
		settings.hideTrafficLights.toggle()
		log("Traffic light hiding \(settings.hideTrafficLights ? "enabled" : "disabled")")
		
		if settings.enableAccessibilityMonitoring {
			windowManager.scan()
			log("Reapplied traffic light hiding")
		}
		
		updateMenu()
	}
	
	@objc private func toggleDebugLogging() {
		settings.enableDebugLogging.toggle()
		log("Debug logging \(settings.enableDebugLogging ? "enabled" : "disabled")")
		updateMenu()
	}
	
	@objc private func quit() {
		log("Quit requested")
		NSApplication.shared.terminate(nil)
	}
	
	
	private func log(_ message: String) {
		if settings.enableDebugLogging {
			print("[NSFreeway AppDelegate] \(message)")
		}
	}
}
