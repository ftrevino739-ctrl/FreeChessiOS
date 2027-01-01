# FreeChessiOS

Standalone iOS app: WKWebView loads chess.com with a floating mod menu.

## Menu

- Custom logo button (Chess.com-inspired mark, no emoji)
- Dark executor-style panel
- **Assistant Modifications** — Enabled, ELO, Maia, Auto Play, delay, arrows, Win %, Eval Bar, Move Analysis (settings only in WebView)
- **Environment** — Hide Ads as on/off switch (ad selectors only)

## Limits

This is **not** the native [chess-assistant](https://github.com/epic0001/chess-assistant) tweak.

| Feature | This app | Native tweak |
|---------|----------|--------------|
| Host | WebView of chess.com site | Injects into Chess.com app |
| Stockfish / Maia on board | No | Yes |
| Arrows on board | No | Yes |
| Auto Play moves pieces | No | Yes |
| Hide Ads | Yes (JS switch) | N/A |

## Build

Open `FreeChessIOS.xcodeproj` in Xcode, set Team, Run or Archive, sign with Sideloadly / Ksign / TrollStore.
