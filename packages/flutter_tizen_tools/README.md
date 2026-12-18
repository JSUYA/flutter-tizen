# flutter_tizen_tools

This proof of concept adds `flutter build tpk` to an existing Tizen app through
the [Flutter tool extension proposal](https://github.com/flutter/rfc/pull/40).
It uses dynamic discovery from [flutter/flutter#194774](https://github.com/flutter/flutter/pull/194774).
The Flutter 3.50.1 SDK pinned by this repository lacks that discovery step.

## Prepare a host SDK

Use a separate checkout of the unmodified PR revision below. Keep this
repository's `flutter/` checkout at its pinned version. The two unpublished
extension API dependencies in `pubspec.yaml` match the PR revision.

```sh
git clone https://github.com/flutter/flutter.git "$HOME/flutter-194774"
git -C "$HOME/flutter-194774" fetch https://github.com/bkonyi/flutter.git 1d778a456c1693c5cc4a891c0e4bbd2285364876
git -C "$HOME/flutter-194774" checkout --detach FETCH_HEAD
export PATH="$HOME/flutter-194774/bin:$PATH"
export FLUTTER_TOOL_EXTENSIONS=true
flutter --version
```

For TPK builds, prepare a [flutter-tizen checkout](../../README.md) with
the [Tizen SDK](../../doc/install-tizen-sdk.md), a signing profile and the
usual build prerequisites. On a fresh checkout, run `bin/flutter-tizen precache`
once from its root to initialize the pinned toolchain and Tizen artifacts.
Set `TIZEN_SDK` or put `sdb` on PATH for device discovery.

## Enable the extension in an app

Run these commands from the app directory containing `pubspec.yaml` and `tizen/`.
Replace the path with the local checkout path.

```sh
flutter pub add dev:flutter_tizen_tools --path=/path/to/flutter-tizen/packages/flutter_tizen_tools
flutter build --help
flutter doctor
flutter devices
flutter build tpk --debug
flutter build tpk
```

Adding the package as a direct dev dependency runs dependency resolution.
When editing the pubspec by hand, run `flutter pub get`. The host discovers
[`extension/flutter_tools/extension.dart`](extension/flutter_tools/extension.dart)
and caches the compiled extension under the app's
`.dart_tool/flutter_tools/extensions/flutter_tizen_tools/`. To check discovery,
run `flutter --no-extensions build --help` or remove the dependency with
`flutter pub remove flutter_tizen_tools`. In both cases `tpk` disappears.

## Build behavior and limits

The extension exposes SDB diagnostics, connected devices and a TPK build
target. The target sends the build context to a [Dart worker](../../tool/build_tpk.dart)
that calls the existing `TizenBuilder.buildTpk` library. This keeps the
compiler and framework compatible with the pinned Tizen engine. The worker
uses a separate `.dart_tool/package_config.tizen.json` for SDK package paths.
The app and its dependencies must also support the pinned Flutter and Dart versions.

The prototype uses the ARM TV defaults and the active signing profile.
Each build writes to `build/tizen/tpk/`, replacing the previous output.
Device discovery does not change the build architecture. Installation,
`flutter run` and hot reload are outside this prototype.
