# FreeChessiOS

Minimal iOS WebView wrapper around https://www.chess.com with a floating mod menu.

This is **not** an injection into the official chess.com App Store binary.  
It is a separate app that loads the website and lets you run JavaScript + show an overlay menu.

## What it does

- Opens chess.com in a full-screen `WKWebView`
- Floating ☰ button (bottom-right)
- Mod menu panel with:
  - Reload
  - Inject console hook (forwards `console.log` to native)
  - Hide ads (generic selectors – verify on live site)
  - Fullscreen board attempt (DOM-dependent)
  - Eval placeholder (ready for engine / WASM later)
  - Clear via reload

## Requirements

- macOS + Xcode 15+ (or later)
- iOS 15.0+ deployment target
- Apple Developer account **or** sideloading tool (AltStore, TrollStore, Sideloadly, etc.)

## Build

1. Open `FreeChessIOS.xcodeproj` in Xcode
2. Set your Team / Bundle Identifier if needed (`com.freechess.ios` by default)
3. Select a device or simulator
4. Product → Archive (for IPA) or just Run

### Sideloading (no paid developer account)

- Use **AltStore**, **TrollStore** (if eligible), or **Sideloadly**
- Export IPA from Xcode or use a tool that builds from the project

## Extending the menu

All menu actions live in `ViewController.swift`.

To add real chess features you will need to:

1. Inspect the live chess.com DOM (Safari Web Inspector or `evaluateJavaScript` + logging)
2. Write precise selectors / mutation observers for the board and pieces
3. Optionally embed Stockfish WASM and bridge evaluation results back through the existing `modMenuBridge`

The current JS helpers are starting points only. Selectors and class names on chess.com change; treat every board-related string as **unverified** until you confirm it on the current site version.

## Files

```
FreeChessIOS/
├── FreeChessIOS/
│   ├── AppDelegate.swift
│   ├── ViewController.swift   ← main logic + menu
│   └── Info.plist
├── FreeChessIOS.xcodeproj/
│   └── project.pbxproj
└── README.md
```

## Status

- Source complete
- **No prebuilt IPA** is published here (cannot be signed in this environment)
- Not verified against the live chess.com page
