# native/ — FreeChess + Stockfish (Theos)

Prepared from the **engine bridge** used by [epic0001/chess-assistant](https://github.com/epic0001/chess-assistant) (`engine.h` / `engine.mm`) and Stockfish 18.

## What this is

| Piece | Status |
|-------|--------|
| Stockfish 18 static lib | Built in CI (`libstockfish.a`) |
| engine.mm UCI bridge | Copied / ready |
| Theos tweak package | Makefile + filter plist |
| Tweak.xm | **Skeleton** — starts engine, FC button runs a test search on startpos |
| Full board FEN / arrows / Auto Play | **Not copied** — requires live Chess.com private hooks (see upstream Tweak.xm) |

## Filter

Loads into `com.chess.iphone` and `com.chess.Chess-Online`.

## CI

`.github/workflows/build-native.yml` — macos-latest, Stockfish arm64, Theos `.deb`, release artifact.

## License

Stockfish is GPL-3.0. See LICENSE-STOCKFISH.txt.
