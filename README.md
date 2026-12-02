<p align="center">
  <img src="docs/icon.png" width="128" alt="Reflet icon">
</p>

<h1 align="center">Reflet</h1>

<p align="center">
  <b>A mirror with a delay, for rehearsing magic on your Mac.</b><br>
  <a href="https://github.com/voising/reflet/releases/latest/download/Reflet-1.0.zip"><b>Download</b></a> · <a href="https://voising.github.io/reflet/">Website</a> · macOS 15+ · Apple silicon &amp; Intel
</p>

---

Practising sleights in front of a mirror has a flaw: you watch your hands *while* doing the move, so you never see what the audience sees. Reflet turns your Mac's camera into a full-screen mirror, then lets you **delay the picture by a few seconds**. Do the move with your eyes on the spectator, and a moment later watch it back.

There is no interface to speak of: just the camera picture, edge to edge, and one discreet control in the corner that fades away when you stop moving the mouse.

## Install

[Download Reflet 1.0](https://github.com/voising/reflet/releases/latest/download/Reflet-1.0.zip), unzip, and drag **Reflet** to Applications. It's signed and notarized, so it opens like any other app; allow camera access when asked.

## Features

- **Full-screen mirror.** Flipped like a real mirror, filling the screen, with no window chrome.
- **Delay from 0 to 30 seconds**, changed at any time from the corner control or the keyboard.
- **Instant replay.** The last 10 seconds are always kept, so pressing `5` right after a move shows it immediately; no waiting for the buffer to fill.
- **Made for standing back.** Single-key shortcuts, a cursor that hides itself, and a screen that never goes to sleep while Reflet is open.
- **No surprise balloons.** macOS hand-gesture reactions (thumbs up → fireworks) are off by default, so a gesture doesn't set them off mid-trick.
- **Private.** Frames live in memory only. Nothing is recorded, saved or sent anywhere, and the app is sandboxed with no network access.
- **Any camera.** Built-in by default; switch to an external webcam or your iPhone (Continuity Camera) from the Camera menu.

## Keyboard

| Key | Action |
| --- | --- |
| `0` – `9` | Set the delay in seconds (`0` is live). Works on AZERTY without Shift. |
| `↑` `↓` (or `→` `←`) | One second more / less |
| `Space` | Switch between live and your last delay |
| `Esc` | Leave full screen |
| `⌃⌘F` | Toggle full screen |

When you raise the delay beyond what has been recorded, for example to 20 s, the picture holds and the corner shows a short countdown until the footage catches up.

## Build

Requires Xcode 26 and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
git clone https://github.com/voising/reflet.git
cd reflet
xcodegen generate
xcodebuild -scheme Reflet -configuration Release -derivedDataPath build \
  DEVELOPMENT_TEAM=<your team ID>      # or: CODE_SIGN_IDENTITY=- for ad-hoc signing
open build/Build/Products/Release/Reflet.app
```

Run the tests with `xcodebuild -scheme Reflet test`. They don't launch the app or touch the camera.

`Tools/release.sh` builds a universal app signed with a Developer ID certificate, notarizes it, and publishes it as a GitHub release, tagged from `MARKETING_VERSION` in `project.yml`.

## How it works

```
camera ──► copy frame ──► ring buffer (≥ 10 s) ──► display link picks the
 (4:2:0)   into own pool   timestamped on the        newest frame older than
                           host clock                 now − delay ──► screen
```

- Frames are copied out of the camera's small buffer pool straight away; holding on to them would stall capture after a fraction of a second.
- 4:2:0 YUV keeps 1080p30 at roughly 93 MB per second of history (about 1 GB at rest, about 2.8 GB at the 30 s maximum).
- Live is simply a delay of zero, so switching never changes how the picture looks.

| File | Role |
| --- | --- |
| `Sources/DelayLine.swift` | Pure, unit-tested time-indexed buffer |
| `Sources/FrameStore.swift` | Thread-safe frame history and copying |
| `Sources/Camera.swift` | Capture session and camera selection |
| `Sources/MirrorView.swift` | Display link and mirrored video layer |
| `Sources/OverlayView.swift` | The corner control (SwiftUI) |
| `Tools/make-icon.swift` | Draws the app icon |

## License

MIT
