# EdgeControls

A macOS menu bar app that turns the edges of your trackpad into controls. Slide a finger along an edge to change volume, brightness or keyboard light, swipe the bottom edge to skip tracks, and double-tap a corner to run an action.

Normal pointing, clicking and scrolling are unaffected: only a touch that starts inside the thin strip at an edge counts.

## Gestures

| Where | Gesture | Result |
| --- | --- | --- |
| Right edge | Slide up or down | Volume |
| Left edge | Slide up or down | Display brightness |
| Top edge | Slide left or right | Keyboard backlight |
| Bottom edge | Long swipe left or right | Previous or next track |
| Bottom edge | Double-tap (optional) | Play or pause |
| Any corner | Double-tap | The action assigned to that corner |

Volume and brightness use the same media keys as the keyboard, so the standard macOS on-screen display appears. A full sweep of an edge is about 16 steps, and each step gives a haptic tick.

Corner actions: Mute, Play/Pause, Next Track, Mission Control, App Exposé, Show Desktop, Lock Screen, Screenshot, Sleep Display, or None. By default the top-right corner mutes and the top-left corner opens Mission Control.

## Options

- **Haptics:** Off, Light, Medium or Strong.
- **Sensitivity and edge width:** how far a finger travels per step, and how wide the edge strip is.
- **Fine control:** hold Shift+Option while sliding for quarter steps, or turn on Precise sliding to make that the default.
- **Pointer hold:** keeps the pointer still while you slide.
- **Swap sides:** brightness on the right, volume on the left.
- **Active area:** let side slides start anywhere on the edge, or only in the bottom three quarters, half or quarter.
- **Require key:** only register gestures while Fn or Option is held.
- **Open at login.**

## Requirements

- macOS 13 or later
- A multitouch trackpad (built-in or Magic Trackpad)
- Xcode or the Swift toolchain, to build it

## Build and run

```sh
git clone https://github.com/siddharth-makwana/EdgeControl.git
cd EdgeControl
./build.sh
open build/EdgeControls.app
```

On first launch, grant the app Accessibility access in System Settings → Privacy & Security → Accessibility (named "Device Control and Data Access" on newer macOS versions). The app needs it to post media keys and hold the pointer. Nothing leaves your Mac.

The build is signed ad hoc, so macOS treats every rebuild as a new app. After rebuilding, remove EdgeControls from the Accessibility list and add it again.

To check the gesture logic without touching the trackpad:

```sh
build/EdgeControls.app/Contents/MacOS/EdgeControls --selftest
```

## How it works

- Raw finger positions come from Apple's private `MultitouchSupport.framework`.
- A pure gesture engine (`GestureEngine.swift`) classifies each single-finger touch by where it first lands and emits steps, swipes and corner taps. Two or more fingers cancel the gesture.
- Actions are posted as system media key events. Keyboard backlight goes through the private `KeyboardBrightnessClient` class when it is available, with the backlight media keys as the fallback.

A diagnostic log is written to `~/Library/Logs/EdgeControls.log`.

## Limitations

- It relies on private Apple frameworks, so a macOS update can break it and it cannot be distributed through the Mac App Store.
- Volume, brightness and the Accessibility flow have been used on one Apple silicon MacBook. Keyboard backlight, Shift+Option fine steps, most corner actions and Open at login have not been confirmed on real hardware.
- Magic Mouse is not supported.
- The app is not notarized and does not update itself.
