import Foundation

@MainActor
final class Settings {
	static let shared = Settings()
	
	private let userDefaults = UserDefaults.standard
	
	private init() {}
	
	
	var hideTrafficLights: Bool {
		get { userDefaults.bool(forKey: "hideTrafficLights") }
		set { userDefaults.set(newValue, forKey: "hideTrafficLights") }
	}
	
	var launchAtLogin: Bool {
		get { userDefaults.bool(forKey: "launchAtLogin") }
		set { userDefaults.set(newValue, forKey: "launchAtLogin") }
	}
	
	var enableAccessibilityMonitoring: Bool {
		get { userDefaults.bool(forKey: "enableAccessibilityMonitoring") }
		set { userDefaults.set(newValue, forKey: "enableAccessibilityMonitoring") }
	}
	
	var enableNativeAppKitAccess: Bool {
		get { userDefaults.bool(forKey: "enableNativeAppKitAccess") }
		set { userDefaults.set(newValue, forKey: "enableNativeAppKitAccess") }
	}
	
	
	var ignoredApplications: [String] {
		get { userDefaults.stringArray(forKey: "ignoredApplications") ?? [] }
		set { userDefaults.set(newValue, forKey: "ignoredApplications") }
	}
	
	var enabledApplications: [String] {
		get { userDefaults.stringArray(forKey: "enabledApplications") ?? [] }
		set { userDefaults.set(newValue, forKey: "enabledApplications") }
	}
	
	
	var hideCloseButton: Bool {
		get { userDefaults.bool(forKey: "hideCloseButton") }
		set { userDefaults.set(newValue, forKey: "hideCloseButton") }
	}
	
	var hideMinimizeButton: Bool {
		get { userDefaults.bool(forKey: "hideMinimizeButton") }
		set { userDefaults.set(newValue, forKey: "hideMinimizeButton") }
	}
	
	var hideZoomButton: Bool {
		get { userDefaults.bool(forKey: "hideZoomButton") }
		set { userDefaults.set(newValue, forKey: "hideZoomButton") }
	}
	
	
	var enableDebugLogging: Bool {
		get { userDefaults.bool(forKey: "enableDebugLogging") }
		set { userDefaults.set(newValue, forKey: "enableDebugLogging") }
	}
	
	
	func registerDefaults() {
		let defaults: [String: Any] = [
			"hideTrafficLights": true,
			"launchAtLogin": false,
			"enableAccessibilityMonitoring": true,
			"enableNativeAppKitAccess": true,
			"ignoredApplications": [],
			"enabledApplications": [],
			"hideCloseButton": true,
			"hideMinimizeButton": true,
			"hideZoomButton": true,
			"enableDebugLogging": true
		]
		userDefaults.register(defaults: defaults)
	}
	
	
	func isApplicationIgnored(_ bundleIdentifier: String) -> Bool {
		ignoredApplications.contains(bundleIdentifier)
	}
	
	func isApplicationEnabled(_ bundleIdentifier: String) -> Bool {
		if enabledApplications.isEmpty {
			return true
		}
		return enabledApplications.contains(bundleIdentifier)
	}
	
	func ignoreApplication(_ bundleIdentifier: String) {
		var ignored = ignoredApplications
		guard !ignored.contains(bundleIdentifier) else { return }
		ignored.append(bundleIdentifier)
		ignoredApplications = ignored
	}
	
	func enableApplication(_ bundleIdentifier: String) {
		var enabled = enabledApplications
		guard !enabled.contains(bundleIdentifier) else { return }
		enabled.append(bundleIdentifier)
		enabledApplications = enabled
	}
	
	func removeIgnoredApplication(_ bundleIdentifier: String) {
		let ignored = ignoredApplications.filter { $0 != bundleIdentifier }
		ignoredApplications = ignored
	}
	
	func removeEnabledApplication(_ bundleIdentifier: String) {
		let enabled = enabledApplications.filter { $0 != bundleIdentifier }
		enabledApplications = enabled
	}
}