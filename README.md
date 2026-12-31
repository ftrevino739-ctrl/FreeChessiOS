# FreeChessiOS

iOS WebView wrapper around https://www.chess.com with a **mod menu styled after** [epic0001/chess-assistant](https://github.com/epic0001/chess-assistant).

> This is **not** a native injection into the official Chess.com app.  
> It is a standalone app that loads the website and shows a floating assistant-style panel.  
> Real board arrows, Stockfish/Maia and Auto Play that move pieces require the Theos tweak approach used by chess-assistant.

## Menu features (UI parity)

- Floating ♟ button (long-press = pause/resume)
- Enabled toggle
- ELO slider 400–3500
- Maia (human-like) toggle
- Auto Play toggle + delay 0–5s
- Arrow count 1–3
- Show Win % / Eval Bar / Move Analysis toggles
- ⚡ Safe Preset (ELO 1000, Maia on, AutoPlay off)
- Copy FEN (best-effort JS)
- Reload / Console hook / Hide ads

## Important limits

| Feature              | This WebView app      | Real chess-assistant tweak      |
|----------------------|------------------------|---------------------------------|
| Opens Chess.com      | Website in WKWebView   | Injects into native app         |
| Board arrows         | Not drawn on board     | Yes (native overlay)            |
| Auto Play moves      | Cannot move pieces     | Yes                             |
| Stockfish / Maia     | UI only                | Embedded engines                |
| Ban risk             | Lower (website only)   | High (breaks fair-play policy)  |

## Build

1. Open `FreeChessIOS.xcodeproj` in Xcode
2. Set your Team / Bundle ID
3. Run or Archive → export IPA
4. Sign with Sideloadly / Ksign / TrollStore

## Files

```
FreeChessIOS/
├── FreeChessIOS/
│   ├── AppDelegate.swift
│   ├── ViewController.swift   ← menu + WebView
│   └── Info.plist
├── FreeChessIOS.xcodeproj/
│   └── project.pbxproj
└── README.md
```

## Status

- Source complete
- Menu UI aligned with chess-assistant controls
- No prebuilt IPA (build on Mac)
- Not verified against live chess.com DOM
