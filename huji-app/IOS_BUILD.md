# iOS Build Guide

This project is a Flutter app with an iOS Runner target. Build it from the
workspace, not from the Xcode project file.

## Open In Xcode

Open:

```text
/Users/xiaoyu/code/huji/huji-app/ios/Runner.xcworkspace
```

In Xcode:

1. Select scheme `Runner`.
2. Select an iPhone Simulator running iOS 18.2 or iOS 18.5.
3. Press `Cmd+B` to build.
4. Press `Cmd+R` to build and run.

Do not open `Runner.xcodeproj` directly. CocoaPods, FFmpeg, and YOLO plugin
integration are wired through `Runner.xcworkspace`.

## Deployment Target

The iOS deployment target is set to `18.0` in:

- `ios/Podfile`
- `ios/Runner.xcodeproj/project.pbxproj`

Pods are also forced to build with `IPHONEOS_DEPLOYMENT_TARGET = 18.0`.

## Verified Command Line Build

The workspace has been verified with:

```bash
xcodebuild -workspace huji-app/ios/Runner.xcworkspace \
  -scheme Runner \
  -configuration Debug \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  -skipPackageUpdates build
```

Expected result:

```text
** BUILD SUCCEEDED **
```

The Flutter build path has also been verified:

```bash
HTTP_PROXY=http://127.0.0.1:7890 \
HTTPS_PROXY=http://127.0.0.1:7890 \
ALL_PROXY=http://127.0.0.1:7890 \
all_proxy=http://127.0.0.1:7890 \
/opt/homebrew/bin/flutter build ios --simulator --debug
```

## Bundled Models

The iOS app bundle includes the on-device classifier models:

- `assets/models/ping_pong_singles.tflite`
- `assets/models/badminton_singles.tflite`

After a successful build they should appear under:

```text
Runner.app/Frameworks/App.framework/flutter_assets/assets/models/
```

## Known Warnings

Xcode or Flutter may warn that several plugins do not support Swift Package
Manager yet. This is currently a warning, not a build failure.

`ffmpeg_kit_flutter_new` may also warn about Apple Silicon iOS 26+ Simulator
arm64 support. Prefer an iOS 18.2 or iOS 18.5 Simulator for local testing.

If Xcode tries to fetch Swift packages and fails because the proxy is not
running, start the proxy at `127.0.0.1:7890` or run the verified command-line
build once so Xcode can reuse the resolved package cache.

Xcode resolves Swift Packages through Git. If the proxy port changes, update
the global Git proxy too:

```bash
git config --global http.proxy http://127.0.0.1:7890
git config --global https.proxy http://127.0.0.1:7890
```

After changing the proxy, restart Xcode and run `File > Packages > Resolve
Package Versions` if package resolution still shows the old port.

## Device Build

For a real iPhone:

1. Open `ios/Runner.xcworkspace`.
2. Select target `Runner`.
3. Open `Signing & Capabilities`.
4. Enable `Automatically manage signing`.
5. Select your Apple Developer Team.
6. If needed, change bundle id `com.hhoa.huji` to a unique id.
7. Select an iOS 18+ device and press `Cmd+R`.
