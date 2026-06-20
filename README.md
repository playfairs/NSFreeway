NSFreeway

NSFreeway is an experimental macOS menu bar utility written in Swift that attempts to remove standard AppKit window controls (close, minimize, and zoom buttons) from application windows.

The project is primarily an exploration of AppKit, NSWindow internals, Accessibility APIs, process enumeration, and window management on modern macOS systems.

Architecture

NSFreeway is implemented as a background AppKit application using NSApplication and NSStatusItem. The application runs without a Dock icon and exposes its functionality through a menu bar interface.

The codebase is intentionally separated into several components:

* AppDelegate
  Responsible for application lifecycle management, menu bar initialization, permission checks, and user interaction.

* WindowManager
  Responsible for enumerating running applications, discovering windows, monitoring window creation events, and applying modifications to eligible windows.

* Settings
  Provides centralized configuration and runtime options.

How It Works

macOS applications are generally composed of one or more NSWindow instances managed by AppKit.

Standard AppKit windows expose three system-provided controls:

* NSWindowCloseButton
* NSWindowMiniaturizeButton
* NSWindowZoomButton

These controls are commonly referred to as the "traffic lights".

When an application owns an NSWindow instance directly, the buttons can be modified through AppKit APIs:

```
window.standardWindowButton(.closeButton)
window.standardWindowButton(.miniaturizeButton)
window.standardWindowButton(.zoomButton)
```

However, macOS security boundaries prevent arbitrary applications from directly accessing NSWindow objects belonging to other processes.

As a result, NSFreeway relies on process discovery and Accessibility APIs to inspect and manipulate external application windows where permitted.

Future versions may explore alternative approaches including:

* Accessibility-based window modification
* Runtime inspection
* Dynamic library injection
* Method swizzling
* Application-specific compatibility layers

NS Prefix

The "NS" prefix originates from NeXTSTEP, the operating system developed by NeXT prior to Apple's acquisition of the company.

Many modern macOS APIs still retain this naming convention:

```
NSApplication
NSWindow
NSView
NSMenu
NSStatusItem
NSWorkspace
```

NSFreeway follows the same convention due to its heavy reliance on AppKit and other NeXT-derived frameworks.

Current Status

The project is currently in early development.

Implemented:

* Swift Package Manager project structure
* AppKit application lifecycle
* Menu bar integration
* Running application enumeration

Planned:

* Accessibility permission handling
* Window enumeration
* Window event monitoring
* Traffic light suppression
* Per-application configuration
* Automatic reapplication when windows are recreated