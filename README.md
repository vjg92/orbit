# Orbit — Samsung TV Remote for macOS

<img src="Preview.png" align="right" width="120" alt="Orbit's frameless TV remote">

Control a Samsung Smart TV from your Mac with [SmartThings](https://www.smartthings.com/). Orbit is a free SwiftUI app with a frameless remote, keyboard shortcuts and a TV picker.

**No separate TV pairing prompt.** If you can already control your TV in SmartThings, you don’t need a physical remote to approve Orbit on the TV. Orbit uses your SmartThings account permissions.

### Download

[Download Orbit for Mac (.zip)](https://github.com/vjg92/orbit/releases/latest/download/Orbit-macOS-arm64.zip) · [Release notes and checksum](https://github.com/vjg92/orbit/releases/latest)

Requires an Apple silicon Mac with macOS 15 or later. Unzip the download, drag **Orbit.app** to **Applications**, then open it. No Xcode or build step required.

Orbit is ad hoc signed and hasn’t been notarized by Apple. If macOS blocks the first launch, review [Apple’s guidance](https://support.apple.com/en-us/102445). If you trust the download, go to **System Settings → Privacy & Security → Open Anyway**.

### Connect your TV

1. If your TV isn’t in SmartThings yet, add it using the mobile app and complete Samsung’s setup.
2. [Create a SmartThings personal access token](https://account.smartthings.com/tokens) with permission to list, read and control devices.
3. Click **SAMSUNG** at the bottom of Orbit, paste the token, click **Connect** and choose your TV.

Orbit stores the token in macOS Keychain and sends commands through the SmartThings cloud. New tokens usually expire after 24 hours. Click **SAMSUNG** to replace the token or switch TVs.

### How to use Orbit

**Move the remote** by clicking and holding the blank black area between the streaming buttons and the **SAMSUNG** logo. Drag it anywhere on your screen, then release the mouse or trackpad. Clicking the logo opens settings instead.

Click the buttons as you would on a physical remote. When Orbit is the active app, you can also use these keyboard shortcuts.

| Action | On the remote | Keyboard |
| --- | --- | --- |
| Power | Click the red power button and choose **Power on** or **Power off** | — |
| Navigate and select | Click the top, bottom, left or right of the ring. Click the centre to select. | Arrow keys, Return |
| Back and Home | Click the curved arrow or house | Esc, H |
| Volume and mute | Click + or − on the left. Click the microphone to mute or unmute. | `+`, `-`, M |
| Change channel | Click the up or down arrow on the right | `]` up, `[` down |
| TV menu and source | Click **123** for the menu or the overlapping screens for inputs | G, S |
| Play or pause | Click the play/pause button | Space |
| Open a streaming app | Click Netflix, Prime Video, Disney+ or Samsung TV Plus | N, V, D, T |

Right-click the remote for more controls, including rewind, fast-forward and exit. Streaming shortcuts vary by TV and region.

### What the light means

Hover over the small light next to the power button to see the latest status.

- **Green for two seconds** means SmartThings accepted the command. Each successful command restarts the timer. The TV may take a moment to respond.
- **Flashing orange** means SmartThings is temporarily limiting requests. Stop pressing buttons, wait for the light to go out, then try again. Orbit uses the wait time SmartThings provides, or 60 seconds if none is supplied.
- **Light blue** means Orbit is connecting or sending a command.
- **Red for five seconds** means something went wrong. Click **SAMSUNG** to read the error.

The light stays off when Orbit is idle.

### Build from source (optional)

On an Apple silicon Mac running macOS 15 or later, install Xcode or the Command Line Tools. Then run:

```sh
git clone https://github.com/vjg92/orbit.git
cd orbit
make
open .build/Orbit.app
```

Orbit is an independent project and is unaffiliated with Samsung.
