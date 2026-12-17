# Orbit

A frameless SwiftUI remote for Samsung TVs registered with SmartThings. Requires Apple silicon and macOS 15 or later.

![Orbit remote](Preview.png)

## Build

Install Xcode or the Command Line Tools and run `make`. Open `.build/Orbit.app`. Run `make test` to check command mappings and indicator timing and render a preview without contacting a TV.

## Connect

Click the Samsung wordmark to select a TV or enter a [SmartThings personal access token](https://account.smartthings.com/tokens) with device list, read and execute permissions. Orbit stores the token in macOS Keychain. Replace expired tokens in the same panel.

Drag the blank lower section to move the remote. Use arrow keys, Return, Escape and H for navigation. The microphone key toggles mute. Right-click for more controls. Green indicates a successful API response for two seconds. Pulsing amber indicates rate limiting. Streaming shortcuts depend on the TV's installed apps and capabilities.
