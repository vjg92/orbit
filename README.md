# Orbit — Samsung TV Remote for macOS

<img src="Preview.png" align="right" width="120" alt="Orbit's frameless TV remote">

Control a Samsung Smart TV from your Mac with [SmartThings](https://www.smartthings.com/). Orbit is a free SwiftUI app with a frameless remote, keyboard shortcuts and a TV picker.

**No separate TV pairing prompt.** If you can already control your TV in SmartThings, you don’t need a physical remote to approve Orbit on the TV. Orbit uses your SmartThings account permissions.

## Download

[Download Orbit for Mac (.zip)](https://github.com/vjg92/orbit/releases/latest/download/Orbit-macOS-arm64.zip) · [Release notes and checksum](https://github.com/vjg92/orbit/releases/latest)

Requires an Apple silicon Mac with macOS 15 or later. Unzip the download, drag **Orbit.app** to **Applications**, then open it. No Xcode or build step required.

Orbit is ad hoc signed and hasn’t been notarized by Apple. If macOS blocks the first launch, review [Apple’s guidance](https://support.apple.com/en-us/102445). If you trust the download, go to **System Settings → Privacy & Security → Open Anyway**.

## Connect your TV

1. If your TV isn’t in SmartThings yet, add it using the mobile app and complete Samsung’s setup.
2. [Create a SmartThings personal access token](https://account.smartthings.com/tokens) with permission to list, read and control devices.
3. Click **SAMSUNG** at the bottom of Orbit, paste the token, click **Connect** and choose your TV.

Orbit stores the token in macOS Keychain and sends commands through the SmartThings cloud. New tokens usually expire after 24 hours. Click **SAMSUNG** to replace the token or switch TVs.

## Build from source (optional)

On an Apple silicon Mac running macOS 15 or later, install Xcode or the Command Line Tools. Then run:

```sh
git clone https://github.com/vjg92/orbit.git
cd orbit
make
open .build/Orbit.app
```

## Controls

Use the arrow keys to navigate, Return to select, Esc to go back and H for Home. The microphone button toggles mute. Right-click for playback controls. Drag the blank area below the streaming buttons to move Orbit.

A green light means SmartThings accepted the command. A pulsing amber light means you’ve hit the rate limit. Streaming shortcuts vary by TV and region.

Orbit is an independent project and is unaffiliated with Samsung.
