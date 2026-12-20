# Marial

Touch- and stylus-first Material Design 3 Wayland desktop shell for Niri, built with Flutter and `flutter-wayland` (no GTK).

## Architecture

- `runner/main.c` + `CMakeLists.txt`: Thin C host linking `flutter_wayland::host` into a zero-argument `./marial` binary.
- `lib/services/`: Pure Dart I/O (`NiriIpcService` over `$NIRI_SOCKET`, `HostWindowService` over `flutter_wayland/window`).
- `lib/state/`: Domain controllers (`BarModeController`, `WorkspaceController`).
- `lib/ui/`: Solid tonal MD3 components (`Floating` 52dp pill islands, `Flat` 36dp full-width bar, `Immersive` edge-reveal strip, and workspace switcher).

## Build & Run (Debug / JIT)

1. Build Flutter assets:
   ```sh
   flutter pub get
   flutter build bundle
   ```
2. Build the native `marial` binary (using the standalone `libflutter_engine.so` matching your Flutter SDK):
   ```sh
   cmake -B build-native -G Ninja \
     -DFLUTTER_EMBEDDER_INCLUDE_DIR=/path/to/embedder \
     -DFLUTTER_ENGINE_LIBRARY=/path/to/libflutter_engine.so
   cmake --build build-native
   ```
3. Run (zero arguments; auto-detects `build/flutter_assets` and `icudtl.dat`):
   ```sh
   ./build-native/marial
   ```
