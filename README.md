# Orbit — Samsung TV Remote for macOS

<img src="Preview.png" align="right" width="120" alt="Orbit's frameless TV remote">

Control a Samsung Smart TV from your Mac with [SmartThings](https://www.smartthings.com/). Orbit is a free SwiftUI app with a frameless remote, keyboard shortcuts and a TV picker.

## Build and open

On an Apple silicon Mac running macOS 15 or later, install Xcode or the Command Line Tools. Then run:

```sh
git clone https://github.com/vjg92/orbit.git
cd orbit
make
open .build/Orbit.app
```

## Connect your TV

1. Add your TV to SmartThings using the mobile app.
2. [Create a SmartThings personal access token](https://account.smartthings.com/tokens) with permission to list, read and control devices.
3. Click **SAMSUNG** at the bottom of Orbit, paste the token, click **Connect** and choose your TV.

Orbit stores the token in macOS Keychain and sends commands through the SmartThings cloud. New tokens usually expire after 24 hours. Click **SAMSUNG** to replace the token or switch TVs.

## Controls

Use the arrow keys to navigate, Return to select, Esc to go back and H for Home. The microphone button toggles mute. Right-click for playback controls. Drag the blank area below the streaming buttons to move Orbit.

A green light means SmartThings accepted the command. A pulsing amber light means you’ve hit the rate limit. Streaming shortcuts vary by TV and region.

Orbit is an independent project and is unaffiliated with Samsung.
