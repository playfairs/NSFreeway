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
        
        for app in apps {
            let windows = enumerateWindows(for: app)
            for window in windows {
                hideTrafficLightsAccessibility(window)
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
        
        for app in apps {
            let windows = enumerateWindows(for: app)
            for window in windows {
                hideTrafficLightsAccessibility(window)
            }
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
        hideWindowButtonsByHierarchyWithLogging(window)
        
        var childrenRef: AnyObject?
        let result = AXUIElementCopyAttributeValue(window, kAXChildrenAttribute as CFString, &childrenRef)
        
        guard result == .success, let children = childrenRef as? [AXUIElement] else { return }
        
        for child in children {
            var roleRef: AnyObject?
            let roleResult = AXUIElementCopyAttributeValue(child, kAXRoleAttribute as CFString, &roleRef)
            
            if roleResult == .success, let role = roleRef as? String, role == kAXToolbarRole {
                let hiddenValue: CFBoolean = kCFBooleanTrue
                let setResult = AXUIElementSetAttributeValue(child, kAXHiddenAttribute as CFString, hiddenValue)
                if setResult == .success {
                    log("Chrome strategy hid toolbar successfully")
                } else {
                    log("Chrome strategy failed to hide toolbar: \(setResult.rawValue)")
                }
            }
        }
    }
    
    private func applyElectronStrategy(_ window: AXUIElement) {
        hideTitleBarByFrame(window)
        hideWindowButtonsByHierarchyWithLogging(window)
    }
    
    private func applyDiscordStrategy(_ window: AXUIElement) {
        hideWindowButtonsDirectlyWithLogging(window)
        hideWindowButtonsByPositionWithLogging(window)
        hideWindowButtonsByHierarchyWithLogging(window)
    }
    
    
    private func hideTrafficLightsAccessibility(_ window: AXUIElement) {
        guard settings.hideTrafficLights else { return }
        
        let windowID = getWindowIdentifier(window) ?? "unknown"
        var allSucceeded = true
        
        log("Attempting to hide traffic lights for window: \(windowID) - first round")
        let directSuccess = hideWindowButtonsDirectlyWithLogging(window)
        let positionSuccess = hideWindowButtonsByPositionWithLogging(window)
        let sizeSuccess = hideWindowButtonsBySizeWithLogging(window)
        let hierarchySuccess = hideWindowButtonsByHierarchyWithLogging(window)
        let disableSuccess = disableWindowButtonsWithLogging(window)
        
        allSucceeded = directSuccess && positionSuccess && sizeSuccess && hierarchySuccess && disableSuccess
        
        log("Attempting to hide traffic lights for window: \(windowID) - second round")
        let directSuccess2 = hideWindowButtonsDirectlyWithLogging(window)
        let positionSuccess2 = hideWindowButtonsByPositionWithLogging(window)
        let sizeSuccess2 = hideWindowButtonsBySizeWithLogging(window)
        let hierarchySuccess2 = hideWindowButtonsByHierarchyWithLogging(window)
        let disableSuccess2 = disableWindowButtonsWithLogging(window)
        
        let allSucceeded2 = directSuccess2 && positionSuccess2 && sizeSuccess2 && hierarchySuccess2 && disableSuccess2
        
        if allSucceeded && allSucceeded2 {
            log("Successfully applied all hiding strategies twice for window: \(windowID)")
        } else {
            log("One or more hiding strategies failed on one or both attempts for window: \(windowID)")
        }
    }
    
    private func hideWindowButtonsDirectlyWithLogging(_ window: AXUIElement) -> Bool {
        var success = true
        
        if settings.hideCloseButton {
            if !hideWindowButtonWithLogging(window, buttonType: kAXCloseButtonAttribute as CFString) {
                success = false
            }
        }
        
        if settings.hideMinimizeButton {
            if !hideWindowButtonWithLogging(window, buttonType: kAXMinimizeButtonAttribute as CFString) {
                success = false
            }
        }
        
        if settings.hideZoomButton {
            if !hideWindowButtonWithLogging(window, buttonType: kAXZoomButtonAttribute as CFString) {
                success = false
            }
        }
        
        return success
    }
    
    private func hideWindowButtonsByPositionWithLogging(_ window: AXUIElement) -> Bool {
        var success = true
        
        let buttonTypes: [CFString] = [
            kAXCloseButtonAttribute as CFString,
            kAXMinimizeButtonAttribute as CFString,
            kAXZoomButtonAttribute as CFString
        ]
        
        for buttonType in buttonTypes {
            var buttonRef: AnyObject?
            let result = AXUIElementCopyAttributeValue(window, buttonType, &buttonRef)
            
            if result == .success, let button = buttonRef {
                let position: [String: Any] = ["x": -1000, "y": -1000]
                let setResult = AXUIElementSetAttributeValue(button as! AXUIElement, kAXPositionAttribute as CFString, position as CFTypeRef)
                if setResult == .success {
                    log("Moved button \(buttonType) offscreen successfully")
                } else {
                    log("Failed to move button \(buttonType) offscreen: \(setResult.rawValue)")
                    success = false
                }
            } else {
                log("Failed to find button \(buttonType) for repositioning: \(result.rawValue)")
                success = false
            }
        }
        
        return success
    }
    
    private func hideWindowButtonsBySizeWithLogging(_ window: AXUIElement) -> Bool {
        var success = true
        
        let buttonTypes: [CFString] = [
            kAXCloseButtonAttribute as CFString,
            kAXMinimizeButtonAttribute as CFString,
            kAXZoomButtonAttribute as CFString
        ]
        
        for buttonType in buttonTypes {
            var buttonRef: AnyObject?
            let result = AXUIElementCopyAttributeValue(window, buttonType, &buttonRef)
            
            if result == .success, let button = buttonRef {
                let size: [String: Any] = ["width": 0.0, "height": 0.0]
                let setResult = AXUIElementSetAttributeValue(button as! AXUIElement, kAXSizeAttribute as CFString, size as CFTypeRef)
                if setResult == .success {
                    log("Resized button \(buttonType) to zero successfully")
                } else {
                    log("Failed to resize button \(buttonType): \(setResult.rawValue)")
                    success = false
                }
            } else {
                log("Failed to find button \(buttonType) for resizing: \(result.rawValue)")
                success = false
            }
        }
        
        return success
    }
    
    private func hideWindowButtonsByHierarchyWithLogging(_ window: AXUIElement) -> Bool {
        var success = true
        
        var childrenRef: AnyObject?
        let result = AXUIElementCopyAttributeValue(window, kAXChildrenAttribute as CFString, &childrenRef)
        
        guard result == .success, let children = childrenRef as? [AXUIElement] else {
            log("Failed to get children for hierarchy hiding: \(result.rawValue)")
            return false
        }
        
        for child in children {
            var roleRef: AnyObject?
            let roleResult = AXUIElementCopyAttributeValue(child, kAXRoleAttribute as CFString, &roleRef)
            
            if roleResult == .success, let role = roleRef as? String, role == kAXButtonRole {
                let hiddenValue: CFBoolean = kCFBooleanTrue
                let setHiddenResult = AXUIElementSetAttributeValue(child, kAXHiddenAttribute as CFString, hiddenValue)
                if setHiddenResult == .success {
                    log("Hierarchy hiding: Hid button successfully")
                } else {
                    log("Hierarchy hiding: Failed to hide button: \(setHiddenResult.rawValue)")
                    success = false
                }
                
                let position: [String: Any] = ["x": -10000, "y": -10000]
                let setPosResult = AXUIElementSetAttributeValue(child, kAXPositionAttribute as CFString, position as CFTypeRef)
                if setPosResult == .success {
                    log("Hierarchy hiding: Moved button offscreen successfully")
                } else {
                    log("Hierarchy hiding: Failed to move button offscreen: \(setPosResult.rawValue)")
                    success = false
                }
                
                let size: [String: Any] = ["width": 0.0, "height": 0.0]
                let setSizeResult = AXUIElementSetAttributeValue(child, kAXSizeAttribute as CFString, size as CFTypeRef)
                if setSizeResult == .success {
                    log("Hierarchy hiding: Resized button to zero successfully")
                } else {
                    log("Hierarchy hiding: Failed to resize button: \(setSizeResult.rawValue)")
                    success = false
                }
            }
            
            if !hideWindowButtonsByHierarchyWithLogging(child) {
                success = false
            }
        }
        
        return success
    }
    
    private func disableWindowButtonsWithLogging(_ window: AXUIElement) -> Bool {
        var success = true
        let buttonTypes: [CFString] = [
            kAXCloseButtonAttribute as CFString,
            kAXMinimizeButtonAttribute as CFString,
            kAXZoomButtonAttribute as CFString
        ]
        
        for buttonType in buttonTypes {
            var buttonRef: AnyObject?
            let result = AXUIElementCopyAttributeValue(window, buttonType, &buttonRef)
            
            if result == .success, let button = buttonRef {
                let enabledValue: CFBoolean = kCFBooleanFalse
                let setEnabledResult = AXUIElementSetAttributeValue(button as! AXUIElement, kAXEnabledAttribute as CFString, enabledValue)
                if setEnabledResult == .success {
                    log("Disabled button \(buttonType) successfully")
                } else {
                    log("Failed to disable button \(buttonType): \(setEnabledResult.rawValue)")
                    success = false
                }
                
                let focusedValue: CFBoolean = kCFBooleanFalse
                let setFocusedResult = AXUIElementSetAttributeValue(button as! AXUIElement, kAXFocusedAttribute as CFString, focusedValue)
                if setFocusedResult != .success {
                    log("Failed to unfocus button \(buttonType): \(setFocusedResult.rawValue)")
                    success = false
                }
            } else {
                log("Failed to find button \(buttonType) for disabling: \(result.rawValue)")
                success = false
            }
        }
        return success
    }
    
    private func hideWindowButtonWithLogging(_ window: AXUIElement, buttonType: CFString) -> Bool {
        var buttonRef: AnyObject?
        let result = AXUIElementCopyAttributeValue(
            window,
            buttonType,
            &buttonRef
        )
        
        guard result == .success,
              let button = buttonRef else {
            log("Failed to find button \(buttonType): \(result.rawValue)")
            return false
        }
        
        let hiddenValue: CFBoolean = kCFBooleanTrue
        let setResult = AXUIElementSetAttributeValue(
            button as! AXUIElement,
            kAXHiddenAttribute as CFString,
            hiddenValue
        )
        
        if setResult == .success {
            log("Successfully hid button \(buttonType)")
            return true
        } else {
            log("Failed to hide button \(buttonType): \(setResult.rawValue)")
            return false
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
    
    private func hideTitleBarByFrame(_ window: AXUIElement) {
        var positionRef: AnyObject?
        var sizeRef: AnyObject?
        let posResult = AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &positionRef)
        let sizeResult = AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &sizeRef)
        guard posResult == .success, sizeResult == .success,
              let position = positionRef as? [String: Double],
              let size = sizeRef as? [String: Double] else {
            log("Failed to get position/size for title bar hiding")
            return
        }
        let x = position["x"] ?? 0
        let y = position["y"] ?? 0
        let width = size["width"] ?? 0
        let height = size["height"] ?? 0
        let windowID = getWindowIdentifier(window) ?? "unknown"
        windowFrames[windowID] = CGRect(x: x, y: y, width: width, height: height)
        let newPosition: [String: Any] = ["x": x, "y": y + 28]
        let setPos = AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, newPosition as CFTypeRef)
        if setPos != .success { log("Failed to move window for title bar hiding: \(setPos.rawValue)") }
        let newHeight = height + 28
        let newSize: [String: Any] = ["width": width, "height": newHeight]
        let setSize = AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, newSize as CFTypeRef)
        if setSize != .success { log("Failed to resize window for title bar hiding: \(setSize.rawValue)") }
    }
    
    private func log(_ message: String) {
        if settings.enableDebugLogging {
            print("[NSFreeway] \(message)")
        }
    }
}
