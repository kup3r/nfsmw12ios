# Most Wanted U — iOS runtime port in development

The target is **Need for Speed: Most Wanted U (2012, Wii U)** running inside an iOS app, with native Metal rendering and multitouch controls. This repository starts from Zen Recomp's macOS adaptations of Golden-Fist-Launcher's Wii U runtime.

## Current state

The `ios/` folder adds an iOS build of the actual C++ runtime, a UIKit-owned CAMetalLayer, an Objective-C++ GameBridge, and touch input wired to VPAD and the NFS trigger hook. The startup code loads Hawaii.rpx, checks it against the compiled program, initializes guest memory and imports, and calls its guest entry point. It does not substitute an animation or a mock game.

**No successful game launch on iOS has been verified.** The supplied source folder contains no Hawaii.rpx or .wua; those are needed to generate the game code. Without them, CI compiles the runtime and frontend only and produces no game app. Runtime compile results are available in Actions; a green compile is not a gameplay compatibility report.

## Touch controls

- Left stick: steering; right stick: camera.
- GAS / ZR and BRAKE / ZL: throttle and braking.
- A, B, X, Y, L, R, +, − and D-pad: Wii U button positions, including menus.
- Each finger owns a control until released or cancelled. Steering and throttle can be held together. Backgrounding clears held inputs. Physical controllers use Apple's GameController and merge with touch state.

The layout is landscape. Binding labels retain the console names until the game's own controls can be checked on an actual device.

## Builds from Windows

The **iOS runtime bring-up** GitHub Actions workflow builds both iPhone and iOS Simulator runtime objects and compiles the Swift/Objective-C++ frontend on macOS runners. It also builds the RPX recompiler and tests concurrent input state, release handling and VPAD bits. It never fetches a game or manufactures generated game tables.

To compile the full game app, a private build environment must be supplied with your own game dump. Keep game data and translated game code out of this public repository. The supported baseline is USA v0, `code/Hawaii.rpx` SHA256:

```text
074e1eef1bc4b3f064a249a2918daa6ea120c43e41aa7b0a3f52620c650dc785
```

For a Windows workflow with no Mac: use a **private** copy of this repository, set the Actions secret `GAME_SOURCE_URL` to a private HTTPS download URL for your own `.wua`, and run **Private game build from your own dump**. The job refuses to run in a public repository. It builds an unsigned app and retains its private artifact for one day. This path is implemented but cannot be validated until a real game dump is supplied. Signing and device testing remain required.

On a macOS build host with Xcode, CMake and Python 3:

```sh
bash ios/build-game.sh /path/to/your/game.wua
# or: bash ios/build-game.sh /path/to/decrypted-game-folder
```

The script builds the host tools, extracts the RPX, rejects unsupported versions, recompiles it to private C++ output and builds `NFSMW12iOS.app` for arm64 iOS 18+. Open `build/game/NFSMWU_iOS.xcodeproj` for signing and installation. Required entitlements are in `ios/NFSMW12iOS.entitlements`; signing must preserve them. Import your own `.wua` or game folder in Files when the app opens. Logs are in the app's Documents/Logs/boot.log and are available through Files sharing.

## Device requirements and unresolved work

The target device is **iPhone 13 (A15), iOS 26.3**. The Metal backend uses GPU buffer addresses and MSL 3.1; startup currently requires an Apple7 or newer GPU. On devices without hardware BC compression, BC1-5 textures are decoded in software after GX2 detiling, for every mip and array/cube/volume slice. BC4/5 signed formats and sRGB sampling are preserved. This path uses more memory than hardware compression and must be checked with the real game on the iPhone 13. `NFS_FORCE_SOFTWARE_BC=1` forces that path on BC-capable development devices.

A 4 GiB guest address reservation requires extended virtual addressing; physical memory use depends on the game. iOS signing and memory limits must be verified on the target device.

macOS frame generation, desktop windows, HDMI AC-3 output and desktop launcher process spawning are excluded from this iOS target. The default requests the game's original timing and 0.5 rendering scale. Metrics remain unavailable until real telemetry is integrated. Suspension gates the GPU command queue and clears input; full interruption/recovery and session teardown still need device validation. A returned boot call means only that startup was scheduled, not that a frame appeared.

## Source provenance

- [Zen Recomp / Most Wanted U](https://github.com/Zen-recomp/Need.for.Speed.Most.Wanted.U-Zen): macOS NFS patch, MIT, included with attribution.
- [Golden-Fist-Launcher](https://github.com/Petexy/Golden-Fist-Launcher): runtime and RPX recompiler, pinned by `tools/wiiu/tekken_base_commit.txt`, downloaded by `ios/prepare.py`.
- h264bsd, ZArchive and AMD addrlib are pinned source dependencies. SDL3, shaderc and SPIRV-Cross are built from source for the target SDK; host Homebrew libraries are not linked into the iOS app.

Original license notices remain in LICENSE and LICENSES. The macOS setup remains under `mac/` for reference. Game files and generated C++ are excluded by `.gitignore`.

The original macOS instructions from the supplied folder are preserved in `docs/UPSTREAM.md`.
