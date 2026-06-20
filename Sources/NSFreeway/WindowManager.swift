import AppKit
import ApplicationServices

@MainActor
final class WindowManager {
    static let shared = WindowManager()
    
    private let settings = Settings.shared
    private var monitoredApplications: Set<pid_t> = []
    private var knownWindows: Set<String> = []
    private var windowFrames: [String: CGRect] = [:]
    
    private init() {}
    
    
    func checkAccessibilityPermissions() -> Bool {
        let accessibilityEnabled = AXIsProcessTrusted()
        
        if accessibilityEnabled {
            log("Accessibility permissions granted")
        } else {
            log("Accessibility permissions not granted")
        }
        
        return accessibilityEnabled
    }
    
    nonisolated func requestAccessibilityPermissions() {
        let options: CFDictionary = [
            "AXTrustedCheckOptionPrompt" as CFString: kCFBooleanTrue
        ] as CFDictionary
        
        _ = AXIsProcessTrustedWithOptions(options)
    }
    
    
    func enumerateRunningApplications() -> [NSRunningApplication] {
        let apps = NSWorkspace.shared.runningApplications
        
        let filteredApps = apps.filter { app in
            guard let bundleIdentifier = app.bundleIdentifier else { return false }
            
            if bundleIdentifier.hasPrefix("com.apple.") {
                return false
            }
            
            if bundleIdentifier == "com.yourcompany.NSFreeway" {
                return false
            }
            
            if settings.isApplicationIgnored(bundleIdentifier) {
                log("Skipping ignored application: \(bundleIdentifier)")
                return false
            }
            
            if !settings.enabledApplications.isEmpty && !settings.isApplicationEnabled(bundleIdentifier) {
                log("Skipping not-enabled application: \(bundleIdentifier)")
                return false
            }
            
            return app.activationPolicy == .regular
        }
        
        log("Found \(filteredApps.count) eligible applications")
        return filteredApps
    }
    
    
    func enumerateWindows(for application: NSRunningApplication) -> [AXUIElement] {
        guard settings.enableAccessibilityMonitoring else {
            log("Accessibility monitoring disabled, skipping window enumeration")
            return []
        }
        
        let pid = application.processIdentifier
        let appElement = AXUIElementCreateApplication(pid)
        
        var windowsRef: AnyObject?
        let result = AXUIElementCopyAttributeValue(
            appElement,
            kAXWindowsAttribute as CFString,
            &windowsRef
        )
        
        guard result == .success,
              let windows = windowsRef as? [AXUIElement] else {
            log("Failed to enumerate windows for \(application.bundleIdentifier ?? "unknown"): \(result.rawValue)")
            return []
        }
        
        log("Found \(windows.count) windows for \(application.localizedName ?? "unknown")")
        return windows
    }
    
    
    func startMonitoring() {
        log("Starting window monitoring")
        scan()
        
        Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.monitorForNewWindows()
            }
        }
    }
    
    func stopMonitoring() {
        log("Stopping window monitoring")
    }
    
    
    private func monitorForNewWindows() {
        guard settings.enableAccessibilityMonitoring else { return }
        
        let apps = enumerateRunningApplications()
        
        for app in apps {
            let windows = enumerateWindows(for: app)
            
            for window in windows {
                if let windowID = getWindowIdentifier(window) {
                    if !knownWindows.contains(windowID) {
                        log("Detected new window: \(windowID)")
                        knownWindows.insert(windowID)
                        processWindow(window, for: app)
                    } else {
                        processWindow(window, for: app)
                    }
                }
            }
        }
    }
    
    
    func scan() {
        log("Starting window scan")
        
        guard checkAccessibilityPermissions() else {
            log("Accessibility permissions not available, requesting...")
            requestAccessibilityPermissions()
            return
        }
        
        let apps = enumerateRunningApplications()
        
        for app in apps {
            processApplication(app)
        }
        
        log("Window scan completed")
    }
    
    private func processApplication(_ application: NSRunningApplication) {
        log("Processing application: \(application.localizedName ?? "unknown")")
        
        let windows = enumerateWindows(for: application)
        
        for window in windows {
            if let windowID = getWindowIdentifier(window) {
                knownWindows.insert(windowID)
            }
            processWindow(window, for: application)
        }
    }
    
    private func processWindow(_ window: AXUIElement, for application: NSRunningApplication) {
        log("Processing window for \(application.localizedName ?? "unknown")")
        
        if let bundleIdentifier = application.bundleIdentifier {
            applyApplicationSpecificStrategy(window, for: bundleIdentifier)
        }
        
        hideTrafficLightsAccessibility(window)
        
        if application.processIdentifier == ProcessInfo.processInfo.processIdentifier {
            hideTrafficLightsNative()
        }
    }
    
    private func applyApplicationSpecificStrategy(_ window: AXUIElement, for bundleIdentifier: String) {
        switch bundleIdentifier {
        case "com.google.Chrome", "org.chromium.Chromium":
            applyChromeStrategy(window)
        case "com.microsoft.VSCode", "com.github.atom":
            applyElectronStrategy(window)
        case "com.hnc.Discord":
            applyDiscordStrategy(window)
        default:
            break
        }
    }
    
    private func applyChromeStrategy(_ window: AXUIElement) {
        hideWindowButtonsByHierarchy(window)
        
        var childrenRef: AnyObject?
        let result = AXUIElementCopyAttributeValue(window, kAXChildrenAttribute as CFString, &childrenRef)
        
        guard result == .success, let children = childrenRef as? [AXUIElement] else { return }
        
        for child in children {
            var roleRef: AnyObject?
            let roleResult = AXUIElementCopyAttributeValue(child, kAXRoleAttribute as CFString, &roleRef)
            
            if roleResult == .success, let role = roleRef as? String, role == kAXToolbarRole {
                let hiddenValue: CFBoolean = kCFBooleanTrue
                _ = AXUIElementSetAttributeValue(child, kAXHiddenAttribute as CFString, hiddenValue)
            }
        }
    }
    
    private func applyElectronStrategy(_ window: AXUIElement) {
        hideTitleBarByFrame(window)
        hideWindowButtonsByHierarchy(window)
    }
    
    private func applyDiscordStrategy(_ window: AXUIElement) {
        hideWindowButtonsDirectly(window)
        hideWindowButtonsByPosition(window)
        hideWindowButtonsByHierarchy(window)
    }
    
    
    private func hideTrafficLightsAccessibility(_ window: AXUIElement) {
        guard settings.hideTrafficLights else { return }
        
        hideWindowButtonsDirectly(window)
        hideWindowButtonsByPosition(window)
        hideWindowButtonsBySize(window)
        hideTitleBarByFrame(window)
        hideWindowButtonsByHierarchy(window)
        disableWindowButtons(window)
    }
    
    private func disableWindowButtons(_ window: AXUIElement) {
        let buttonTypes: [CFString] = [
            kAXCloseButtonAttribute as CFString,
            kAXMinimizeButtonAttribute as CFString,
            kAXZoomButtonAttribute as CFString
        ]
        
        for buttonType in buttonTypes {
            var buttonRef: AnyObject?
            let result = AXUIElementCopyAttributeValue(window, buttonType, &buttonRef)
            
            guard result == .success, let button = buttonRef else { continue }
            
            let enabledValue: CFBoolean = kCFBooleanFalse
            _ = AXUIElementSetAttributeValue(button as! AXUIElement, kAXEnabledAttribute as CFString, enabledValue)
            
            let focusedValue: CFBoolean = kCFBooleanFalse
            _ = AXUIElementSetAttributeValue(button as! AXUIElement, kAXFocusedAttribute as CFString, focusedValue)
        }
    }
    
    private func hideWindowButtonsDirectly(_ window: AXUIElement) {
        if settings.hideCloseButton {
            hideWindowButton(window, buttonType: kAXCloseButtonAttribute as CFString)
        }
        
        if settings.hideMinimizeButton {
            hideWindowButton(window, buttonType: kAXMinimizeButtonAttribute as CFString)
        }
        
        if settings.hideZoomButton {
            hideWindowButton(window, buttonType: kAXZoomButtonAttribute as CFString)
        }
    }
    
    private func hideWindowButtonsByPosition(_ window: AXUIElement) {
        let buttonTypes: [CFString] = [
            kAXCloseButtonAttribute as CFString,
            kAXMinimizeButtonAttribute as CFString,
            kAXZoomButtonAttribute as CFString
        ]
        
        for buttonType in buttonTypes {
            var buttonRef: AnyObject?
            let result = AXUIElementCopyAttributeValue(window, buttonType, &buttonRef)
            
            guard result == .success, let button = buttonRef else { continue }
            
            let position: [String: Any] = ["x": -1000, "y": -1000]
            _ = AXUIElementSetAttributeValue(button as! AXUIElement, kAXPositionAttribute as CFString, position as CFTypeRef)
        }
    }
    
    private func hideWindowButtonsBySize(_ window: AXUIElement) {
        let buttonTypes: [CFString] = [
            kAXCloseButtonAttribute as CFString,
            kAXMinimizeButtonAttribute as CFString,
            kAXZoomButtonAttribute as CFString
        ]
        
        for buttonType in buttonTypes {
            var buttonRef: AnyObject?
            let result = AXUIElementCopyAttributeValue(window, buttonType, &buttonRef)
            
            guard result == .success, let button = buttonRef else { continue }
            
            let size: [String: Any] = ["width": 0.0, "height": 0.0]
            _ = AXUIElementSetAttributeValue(button as! AXUIElement, kAXSizeAttribute as CFString, size as CFTypeRef)
        }
    }
    
    private func hideTitleBarByFrame(_ window: AXUIElement) {
        var positionRef: AnyObject?
        var sizeRef: AnyObject?
        
        let posResult = AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &positionRef)
        let sizeResult = AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &sizeRef)
        
        guard posResult == .success, sizeResult == .success,
              let position = positionRef as? [String: Double],
              let size = sizeRef as? [String: Double] else {
            return
        }
        
        let x = position["x"] ?? 0
        let y = position["y"] ?? 0
        let width = size["width"] ?? 0
        let height = size["height"] ?? 0
        
        let windowID = getWindowIdentifier(window) ?? "unknown"
        windowFrames[windowID] = CGRect(x: x, y: y, width: width, height: height)
        
        let newPosition: [String: Any] = ["x": x, "y": y + 28]
        _ = AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, newPosition as CFTypeRef)
        
        let newHeight = height + 28
        let newSize: [String: Any] = ["width": width, "height": newHeight]
        _ = AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, newSize as CFTypeRef)
    }
    
    private func hideWindowButtonsByHierarchy(_ window: AXUIElement) {
        var childrenRef: AnyObject?
        let result = AXUIElementCopyAttributeValue(window, kAXChildrenAttribute as CFString, &childrenRef)
        
        guard result == .success, let children = childrenRef as? [AXUIElement] else { return }
        
        for child in children {
            var roleRef: AnyObject?
            let roleResult = AXUIElementCopyAttributeValue(child, kAXRoleAttribute as CFString, &roleRef)
            
            if roleResult == .success, let role = roleRef as? String, role == kAXButtonRole {
                let hiddenValue: CFBoolean = kCFBooleanTrue
                _ = AXUIElementSetAttributeValue(child, kAXHiddenAttribute as CFString, hiddenValue)
                
                let position: [String: Any] = ["x": -10000, "y": -10000]
                _ = AXUIElementSetAttributeValue(child, kAXPositionAttribute as CFString, position as CFTypeRef)
                
                let size: [String: Any] = ["width": 0.0, "height": 0.0]
                _ = AXUIElementSetAttributeValue(child, kAXSizeAttribute as CFString, size as CFTypeRef)
            }
            
            hideWindowButtonsByHierarchy(child)
        }
    }
    
    private func hideWindowButton(_ window: AXUIElement, buttonType: CFString) {
        var buttonRef: AnyObject?
        let result = AXUIElementCopyAttributeValue(
            window,
            buttonType,
            &buttonRef
        )
        
        guard result == .success,
              let button = buttonRef else {
            log("Failed to find button \(buttonType): \(result.rawValue)")
            return
        }
        
        let hiddenValue: CFBoolean = kCFBooleanTrue
        let setResult = AXUIElementSetAttributeValue(
            button as! AXUIElement,
            kAXHiddenAttribute as CFString,
            hiddenValue
        )
        
        if setResult == .success {
            log("Successfully hid button \(buttonType)")
        } else {
            log("Failed to hide button \(buttonType): \(setResult.rawValue)")
        }
    }
    
    
    private func hideTrafficLightsNative() {
        guard settings.enableNativeAppKitAccess else { return }
        guard settings.hideTrafficLights else { return }
        
        for window in NSApp.windows {
            if settings.hideCloseButton {
                if let closeButton = window.standardWindowButton(.closeButton) {
                    closeButton.isHidden = true
                    log("Hid close button for native window")
                }
            }
            
            if settings.hideMinimizeButton {
                if let minimizeButton = window.standardWindowButton(.miniaturizeButton) {
                    minimizeButton.isHidden = true
                    log("Hid minimize button for native window")
                }
            }
            
            if settings.hideZoomButton {
                if let zoomButton = window.standardWindowButton(.zoomButton) {
                    zoomButton.isHidden = true
                    log("Hid zoom button for native window")
                }
            }
        }
    }
    
    
    private func getWindowIdentifier(_ window: AXUIElement) -> String? {
        var titleRef: AnyObject?
        let titleResult = AXUIElementCopyAttributeValue(
            window,
            kAXTitleAttribute as CFString,
            &titleRef
        )
        
        var pid: pid_t = 0
        AXUIElementGetPid(window, &pid)
        
        let title = (titleResult == .success ? (titleRef as? String) ?? "" : "")
        return "\(pid):\(title)"
    }
    
    
    private func log(_ message: String) {
        if settings.enableDebugLogging {
            print("[NSFreeway] \(message)")
        }
    }
}