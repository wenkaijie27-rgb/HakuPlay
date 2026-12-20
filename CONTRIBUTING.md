# Contributing to Playfolio

Thank you for helping improve **Playfolio** — an open-source, lightweight, native macOS All-in-One launcher for classic & indie PC games.

## Project Values & Boundaries

1. **MIT Host Shell / Out-of-Process GPL Isolation**:
   - The host Swift packages (`HakuCore`, `HakuWebRuntime`, `HakuOCR`, `Playfolio`) remain **MIT-licensed**.
   - Never link GPL/LGPL runtime libraries (EasyRPG Player, mkxp-z, KirikiriSDL2, ONScripter-Yuri, Wine, etc.) statically or dynamically into the host binary. All external runtimes run as isolated child processes managed by `RuntimeLauncher` and `RuntimeStorageManager`.
2. **User-First Compatibility**:
   - Features should prioritize helping players actually run, translate, and troubleshoot their games cleanly (MTool dictionaries, Shift-JIS/GBK ZIP decoding, Apple Vision Local OCR, actionable `LaunchDiagnostics`, and CJK font provisioning).
3. **Calm Native Design Language**:
   - Keep main windows aligned with restrained matte dark macOS design; reserve native Liquid Glass (`.glassEffect`) for floating overlays, toasts, and translucent viewfinders.

## Local Development

```bash
# Run SwiftPM unit tests (supports both Xcode and CommandLineTools)
./scripts/test.sh

# Build Apple Silicon bundle (macOS 27)
./scripts/build-app.sh

# Build Intel Lite bundle (macOS 26)
./scripts/build-app.sh --lite-intel

# Full dual-arch release packaging (DMG, ZIP, SHA256SUMS.txt)
./scripts/package-release.sh
```

## SwiftUI & Toolchain Notes

- **CommandLineTools compatibility**: Do not introduce `@State` in SwiftUI views when `libSwiftUIMacros.dylib` may be absent on CommandLineTools-only setups; use `@StateObject` + `ObservableObject` or `@Observable` on `AppState`.
- **Swift 6 strict concurrency**: All `HakuCore` model and utility types should conform to `Sendable`; view-layer state should be `@MainActor`.
- **Non-blocking panels**: Always use asynchronous `NSOpenPanel.begin` / `NSSavePanel.begin` rather than `runModal()`.

## Submitting Changes

1. Add or update unit tests under `Tests/HakuCoreTests/` for core logic changes (fingerprinting, archive decoding, diagnostics, runtime governance, Wine registry/CJK fonts).
2. Run `./scripts/test.sh` and both `./scripts/build-app.sh` variants before submitting a pull request.
3. Keep `PROGRESS.md` updated when introducing user-facing capabilities or compatibility fixes.

The Swift executable product is Playfolio. Keep the internal HakuPlay target, existing bundle identifiers, preference keys, update repository and storage roots compatible with earlier releases. The V7 icon sources are in `Resources/AppIcon.icon` with matching light and dark ICNS files.
