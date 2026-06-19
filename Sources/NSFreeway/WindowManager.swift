import AppKit

@MainActor
final class WindowManager {
    static let shared = WindowManager()

    private init() {}

    func scan() {
        let apps = NSWorkspace.shared.runningApplications

        for app in apps {
            print(
                app.localizedName ??
                app.bundleIdentifier ??
                "Unknown"
            )
        }
    }
}