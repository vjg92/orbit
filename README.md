# Orbit — Samsung TV Remote for macOS

<img src="Preview.png" align="right" width="120" alt="Orbit's frameless TV remote">

Control a Samsung Smart TV from your Mac with [SmartThings](https://www.smartthings.com/). Orbit is a free SwiftUI app with a frameless remote, keyboard shortcuts and a TV picker.

**Already using SmartThings?** Orbit’s cloud controls use your existing account permissions without a separate approval prompt on the TV. Turning on a sleeping TV and approving a new local connection are separate steps.

### Testing local pairing and Wake-on-LAN

These features are experimental. [Build this branch](#build-from-source-optional) to try them. The stable v1.0.0 download uses SmartThings only.

For local control, connect to SmartThings first. Turn on the TV, click **SAMSUNG**, select the TV, then enter its local IP address and click **Pair locally**. Use a trusted home network. Orbit checks that it can reconnect before saving the TV’s pairing token in Keychain.

On a Samsung S85F, discovery worked but the TV remained in standby after wake packets were sent. Approval through SmartThings and persistent local control still need testing on hardware.

### Power controls and Wake-on-LAN

In the test build, the red power button opens a menu with two separate ways to turn on the TV.

- **Power on via Orbit** and **Power off** send regular remote commands through SmartThings or a paired local connection. Neither command sends a Wake-on-LAN packet.
- **Wake TV (WoL)** sends a special network packet to the TV’s MAC address. It can only wake a compatible TV from standby. It requires no pairing or token and cannot turn the TV off.

### Lost your remote and the TV is off?

**If Orbit can’t wake the TV**, try the power button in Samsung’s SmartThings mobile app if the TV is already connected to your account. Otherwise, use a compatible physical remote or press the [controller button on the TV](https://www.samsung.com/au/support/tv-audio-video/control-tv-without-remote/). Look underneath the screen near the red standby light, usually in the centre or on the right.

**Wake-on-LAN (WoL) is experimental and isn’t included in v1.0.0.** In the test build, connect your Mac to the TV’s local network, click the red power button, choose **Wake TV (WoL)**, select your TV and click **Wake TV**. No SmartThings token is needed for this step.

Orbit can sometimes find a TV in standby even when it won’t wake. If the screen stays off, turn the TV on using one of the options above. On supported Samsung models, check **Settings → All Settings → Connections → Network → Expert Settings → Power On with Mobile**. Menu names vary, and enabling this setting doesn’t guarantee WoL will work.

If you choose **Pair locally** in the test build, the TV may ask you to select **Allow**. Try the SmartThings mobile remote or Orbit’s SmartThings arrow and OK buttons if you already have cloud access. If the TV ignores those controls, you may need a physical remote to approve pairing.

### Download

[Download Orbit for Mac (.zip)](https://github.com/vjg92/orbit/releases/latest/download/Orbit-macOS-arm64.zip) · [Release notes and checksum](https://github.com/vjg92/orbit/releases/latest)

Requires an Apple silicon Mac with macOS 15 or later. Unzip the download, drag **Orbit.app** to **Applications**, then open it. No Xcode or build step required.

Orbit is ad hoc signed and hasn’t been notarized by Apple. If macOS blocks the first launch, review [Apple’s guidance](https://support.apple.com/en-us/102445). If you trust the download, go to **System Settings → Privacy & Security → Open Anyway**.

### Connect your TV

1. If your TV isn’t in SmartThings yet, add it using the mobile app and complete Samsung’s setup.
2. Open [SmartThings Personal Access Tokens](https://account.smartthings.com/tokens), sign in with the Samsung account that controls your TV and click **Generate new token**.
3. Name the token **Orbit**. Under **Authorized Scopes → Devices**, select only these three checkboxes and leave all other scopes unchecked.

   - **List all devices**
   - **See all devices**
   - **Control all devices**

4. Click **Generate Token** and copy the token. In Orbit, click **SAMSUNG**, paste the token, click **Connect** and choose your TV.

Orbit stores the token in macOS Keychain and sends commands through the SmartThings cloud. New tokens usually expire after 24 hours. Click **SAMSUNG** to replace the token or switch TVs.

### How to use Orbit

**Move the remote** by dragging any blank part of its black casing, including the space to the right of the power button. Release the mouse or trackpad to drop it. Click **SAMSUNG** to open settings.

Click the buttons as you would on a physical remote. When Orbit is the active app, you can also use these keyboard shortcuts.

| Action | On the remote | Keyboard |
| --- | --- | --- |
| Power | Click the red power button and choose **Power on** (**Power on via Orbit** in the test build) or **Power off** | — |
| Wake-on-LAN (test build) | Click the red power button and choose **Wake TV (WoL)** | — |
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

- **Green for two seconds** means SmartThings accepted the command or Orbit sent it over Wi-Fi. Each successful command restarts the timer. The TV may take a moment to respond.
- **Flashing orange** means SmartThings is temporarily limiting requests. Stop pressing buttons, wait for the light to go out, then try again. Orbit uses the wait time SmartThings provides, or 60 seconds if none is supplied.
- **Light blue** means Orbit is connecting or sending a command.
- **Red for five seconds** means something went wrong. Click **SAMSUNG** to read the error.

The light stays off when Orbit is idle.

### Build from source (optional)

On an Apple silicon Mac running macOS 15 or later, install Xcode or the Command Line Tools. Then run:

```sh
git clone --branch feature/local-pairing https://github.com/vjg92/orbit.git
cd orbit
make
open .build/Orbit.app
```

Orbit is an independent project and is unaffiliated with Samsung.
