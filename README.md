# ✦ Spark (iOS)

Matte minimalist iOS Luau overlay & workspace (`Spark.dylib`) built to the **Spark Design System** (`#161618` / `#1D1D20` / `#26262A`, accent `#2B95F2`).

## Features
- **No-Auth Boot:** Opens directly to the draggable `✦` floating button and main workspace.
- **Full English Spark UI:** `Home`, `Editor` (Luau syntax highlight + multi-tab + file browser), `Scripts` (Built-in + live `ScriptBlox` & `Rscripts` search), `Console` (`All`/`Spark`/`Roblox` + auto-scroll), and `Settings` (8 presets, opacity slider, behavior toggles).
- **Native iOS sUNC Layer:** Sandboxed FS (`Documents/Spark`), `NSURLSession` HTTP/WebSocket bridge, `CommonCrypto` hashing & AES, `UIPasteboard`, and pass-through `CAShapeLayer` `Drawing` overlay.
- **Isolated `// FILL:` Offsets:** Version-dependent `Roblox.ipa` addresses are isolated in [SparkOffsets.h](src/bridge/SparkOffsets.h) with a full discovery recipe in [OFFSETS.md](OFFSETS.md).

## Build via GitHub Actions
1. Push this directory to a GitHub repository.
2. Open **Actions → Build Spark iOS → Run workflow**.
   - Leave `ipa_url` empty to build `Spark.dylib` alone.
   - Or pass a direct URL to your decrypted `Roblox.ipa` to receive `Spark-unsigned.ipa` (`CFBundleDisplayName = Spark`, `Spark.dylib` injected into `Frameworks/`).
3. Download the artifact and sign `Spark-unsigned.ipa` with your iOS certificate (ESign, Feather, Sideloadly, or `zsign`).
