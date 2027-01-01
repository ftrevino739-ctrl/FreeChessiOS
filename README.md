# FreeChessiOS

WebView wrapper for chess.com with floating orb menu (glass full-screen panel).

## Build unsigned IPA (GitHub Actions)

1. Actions → **Build FreeChess unsigned IPA** → Run workflow
2. Or push to `main`
3. Artifact + Release tag `v1.0.N` with `FreeChess-unsigned.ipa`

Sign with Sideloadly / Ksign / TrollStore. Unsigned IPA is not installable as-is on stock iOS.

## Local (Mac)

```bash
xcodebuild -project FreeChessIOS.xcodeproj -scheme FreeChessIOS -configuration Release -sdk iphoneos \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
```

## Status

- Menu: full-screen glass + X, draggable orb
- Features (WebView): arrows SVG, hide ads, play-move simulation (best-effort)
- Native Theos + Stockfish: see `native/`
