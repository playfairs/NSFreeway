# NSFreeway Roadmap

## Current Status

### Completed
- Swift Package Manager project structure
- AppKit application lifecycle
- Menu bar integration with status item
- Accessibility permission checking and automatic requesting
- Running application enumeration
- Window enumeration via Accessibility API
- Periodic window monitoring (2-second intervals)
- Multiple Accessibility API suppression strategies (direct hiding, position manipulation, size manipulation, frame manipulation, hierarchy traversal, button disabling)
- Application-specific compatibility strategies (Chrome, Electron, Discord)
- UserDefaults-based settings system
- Feature flags and configuration
- Per-application ignore/enable lists
- Debug logging system
- Runtime integration abstraction layer
- Swift 6 concurrency compliance

### Critical Discovery
**The Accessibility API approach has fundamental limitations:**
- Applications can ignore Accessibility API attributes (hidden, position, size)
- Apps frequently recreate UI elements, undoing changes
- Many applications use custom window implementations that bypass standard AppKit
- The Accessibility API can only suggest UI changes, not enforce them
- **Result: Traffic lights remain visible despite successful API calls**

### The Real Solution
To actually hide traffic lights reliably, NSFreeway must use **method swizzling** and **dynamic library injection**:
- Inject code into target application processes
- Swizzle NSWindow methods to intercept window creation
- Modify standardWindowButton() to return nil or hidden buttons
- Requires code signing with special entitlements
- Requires per-application compatibility patches

---

## Implementation Path (The Only Way This Actually Works)

### Phase 1: Dynamic Library Injection Foundation (REQUIRED)

**This is the critical path - without this, traffic light hiding will not work reliably.**

#### 1.1 Code Signing Setup
- [ ] Obtain Apple Developer account
- [ ] Create code signing certificate
- [ ] Configure entitlements for dynamic library injection
- [ ] Required entitlement: `com.apple.security.cs.allow-jit`
- [ ] Required entitlement: `com.apple.security.cs.allow-unsigned-executable-memory`
- [ ] Required entitlement: `com.apple.security.cs.disable-library-validation`

#### 1.2 Injection Framework
- [ ] Implement process injection using `mach_inject` or similar
- [ ] Create dylib that can be loaded into target processes
- [ ] Handle both Intel and Apple Silicon architectures
- [ ] Implement proper error handling and rollback
- [ ] Add injection failure detection and logging

#### 1.3 Security Hardening
- [ ] Implement code signature validation
- [ ] Add anti-tampering measures
- [ ] Create secure IPC between main app and injected code
- [ ] Implement proper cleanup on process termination
- [ ] Add crash-safe injection mechanisms

### Phase 2: Method Swizzling Implementation

#### 2.1 NSWindow Method Swizzling
- [ ] Swizzle `standardWindowButton(_:)` to return nil
- [ ] Swizzle `setTitle(_:)` to handle title bar modifications
- [ ] Swizzle `setStyleMask(_:)` to intercept style changes
- [ ] Implement safe swizzling with original method preservation
- [ ] Add swizzling state management

#### 2.2 Runtime Inspection
- [ ] Implement Objective-C runtime inspection for NSWindow subclasses
- [ ] Detect custom window implementations (Electron, Qt, etc.)
- [ ] Handle different AppKit versions and macOS versions
- [ ] Add fallback mechanisms for non-standard implementations
- [ ] Implement method signature detection

#### 2.3 Button Hiding Logic
- [ ] Implement direct button hiding via swizzled methods
- [ ] Handle button recreation by applications
- [ ] Add button state tracking
- [ ] Implement proper cleanup on window destruction
- [ ] Handle fullscreen and tabbed window states

### Phase 3: Application-Specific Compatibility

#### 3.1 Electron Applications
- [ ] Detect Electron apps via process inspection
- [ ] Implement Electron-specific window handling
- [ ] Handle Chromium DevTools Protocol integration
- [ ] Add Electron version detection and adaptation
- [ ] Test with VS Code, Discord, Slack, etc.

#### 3.2 Native AppKit Applications
- [ ] Implement standard AppKit window handling
- [ ] Handle different window styles (borderless, textured, etc.)
- [ ] Add support for custom title bar implementations
- [ ] Handle toolbar integration
- [ ] Test with Safari, Finder, Mail, etc.

#### 3.3 Cross-Platform Frameworks
- [ ] Add Qt application detection and handling
- [ ] Implement Flutter application compatibility
- [ ] Add React Native application support
- [ ] Handle Java-based applications (IntelliJ, etc.)
- [ ] Create framework-specific compatibility patches

### Phase 4: User Interface and Management

#### 4.1 Preferences Window
- [ ] Create full preferences window with tabbed interface
- [ ] Add per-application rules management
- [ ] Implement application detection and selection
- [ ] Add button visibility toggles per application
- [ ] Create import/export functionality

#### 4.2 Launch at Login
- [ ] Implement ServiceManagement framework integration
- [ ] Add launch-at-login toggle in preferences
- [ ] Handle auto-update scenarios
- [ ] Add crash recovery on login
- [ ] Implement proper cleanup on uninstall

#### 4.3 Status and Monitoring
- [ ] Add real-time injection status display
- [ ] Show per-application suppression status
- [ ] Implement injection failure alerts
- [ ] Add application compatibility warnings
- [ ] Create diagnostic information export

---

## Technical Requirements

### Development Environment
- Xcode 15+ for proper code signing
- macOS 13+ for testing
- Apple Silicon and Intel Macs for architecture testing
- Multiple target applications for compatibility testing

### Code Signing Requirements
- Apple Developer Program membership ($99/year)
- Developer ID certificate for distribution
- Custom entitlements file for injection capabilities
- Provisioning profile for signed applications
- Notarization for macOS distribution

### Security Considerations
- This approach requires invasive system modifications
- May trigger antivirus/security software
- Could be flagged by macOS security mechanisms
- Requires user trust and explicit permission
- Must include proper security documentation

### Distribution Challenges
- Mac App Store will likely reject injection-based apps
- Must distribute outside App Store (direct download)
- Users must manually grant security permissions
- Gatekeeper may block unsigned or improperly signed apps
- Requires user education on security implications

---

## Milestones (Revised for Injection-Based Approach)

### v0.5.0 - Injection Foundation
- Code signing setup and entitlements configuration
- Basic dynamic library injection framework
- Process injection and dylib loading
- Security hardening and validation
- Initial IPC between main app and injected code

### v0.6.0 - Method Swizzling
- NSWindow method swizzling implementation
- standardWindowButton() swizzling
- Runtime inspection and detection
- Basic button hiding via swizzled methods
- Safe swizzling with preservation

### v0.7.0 - Application Compatibility
- Electron application support
- Native AppKit application support
- Cross-platform framework detection
- Per-application compatibility patches
- Comprehensive testing suite

### v0.8.0 - User Interface
- Full preferences window
- Per-application rules management
- Launch at login functionality
- Real-time status monitoring
- Diagnostic and troubleshooting tools

### v1.0.0 - Production Release
- Comprehensive code signing and notarization
- Wide application compatibility
- Security documentation
- User education materials
- Stable distribution mechanism

---

## Important Notes

### Why This Approach is Necessary
The Accessibility API, while safe and compatible, cannot reliably hide traffic lights because:
- It's a suggestion mechanism, not an enforcement mechanism
- Applications can and do ignore its attributes
- UI frameworks recreate elements, undoing changes
- No way to prevent applications from overriding changes

### Why Injection is the Only Viable Path
- Method swizzling allows intercepting window creation at the source
- Can modify NSWindow behavior before applications see it
- Works at the framework level, not the API level
- Can handle custom implementations by patching framework methods
- Proven approach used by many window management utilities

### Risks and Considerations
- **Security**: Requires invasive system modifications
- **Compatibility**: May break with macOS updates
- **Distribution**: Cannot be distributed via Mac App Store
- **Maintenance**: Requires ongoing updates for macOS changes
- **User Trust**: Requires explicit security permissions

### Alternative: External Tools
Consider using existing window management tools that already implement these techniques:
- Rectangle (window management)
- BetterTouchTool (customization)
- HazeOver (distraction reduction)
- These tools have already solved the injection and compatibility challenges

---

## Contributing

This roadmap focuses on the injection-based approach required for actual functionality. Contributions should prioritize:

1. **Phase 1** (Injection Foundation) - this is the critical path
2. **Security** - proper code signing and entitlements
3. **Compatibility** - per-application testing and patches
4. **Documentation** - security and user education

**Note:** The current Accessibility API implementation provides a safe foundation but cannot achieve the core goal. Future development must focus on the injection path to make NSFreeway actually functional.
