import AppKit

let app = NSApplication.shared
let delegate = AppDelegate() // 'AppDelegate' is not in Scope?

app.delegate = delegate
app.setActivationPolicy(.accessory)

app.run()