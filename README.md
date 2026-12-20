# FocusDeck

FocusDeck is a calm, mobile-first study review planner for Chinese junior-high students preparing for the zhongkao (中考) entrance exam. It turns a limited amount of study time into a weighted daily plan, combines that plan with a Pomodoro timer and spaced mistake review, and makes weekly progress visible without adding clutter.

This project was created for the **Cosmo Hacks 2026 Middle/High School division** under the theme **Tech for Student & Community Life**.

## Features

- **今日计划:** editable exam countdown and a deterministic daily review plan. Weak subjects receive more plan slots, while the topic rotation changes each day.
- **专注:** a 25/5 Pomodoro timer with pause, resume, reset, circular progress, and a link to a selected plan task.
- **错题本:** persistent mistake entries with correct approaches and a 1/3/7/14-day review cadence.
- **进度:** seven-day task completion, focus minutes, streak count, and a dependency-free bar chart.
- **Local-first storage:** all user changes are JSON-encoded in `shared_preferences`, with safe seed fallbacks if stored data is corrupt.
- **Focused interface:** Material 3, soft color, rounded cards, subtle blur, and lightweight implicit animation.

## Demo data and privacy

Every bundled subject result, progress record, question summary, and mistake is fictional. Demo entries are labeled **虚构示例** in the app and do not describe a real person. FocusDeck has no account system, network service, analytics, or bundled credentials; v1 data remains on the device.

The initial exam date (June 20, 2027) is also fictional and can be changed with the calendar button.

## Tech stack

- Flutter and Dart (one codebase for Android and iOS)
- Material 3
- `shared_preferences` as the only runtime package
- Pure Dart plan-generation logic with unit tests
- GitHub Actions release builds

The supported baseline is Dart `>=3.4.0 <4.0.0` and Flutter `>=3.22.0`.

## Local setup and builds

Install a stable Flutter SDK, then fill in generated platform files that are intentionally not stored in this repository:

```bash
flutter create --platforms=android,ios --project-name focusdeck --org com.focusdeck /tmp/focusdeck_scaffold
rsync -a --ignore-existing /tmp/focusdeck_scaffold/android/ android/
rsync -a --ignore-existing /tmp/focusdeck_scaffold/ios/ ios/
flutter pub get
flutter test
flutter analyze
```

Build Android on Linux or macOS:

```bash
flutter build apk --release
```

Build iOS on macOS with Xcode installed:

```bash
flutter build ios --release --no-codesign
```

The checked-in Android release configuration uses the debug signing configuration so CI can produce a hackathon demo APK without secrets. Use a private release keystore before publishing to an app store.

## Platform scaffold fill-in

Flutter-generated projects contain generated or binary files that should not be recreated by hand. In particular, this repository intentionally omits:

- `android/gradlew`, `android/gradlew.bat`, and `android/gradle/wrapper/gradle-wrapper.jar`
- `android/local.properties`
- `ios/Runner.xcodeproj` and the generated iOS Flutter configuration

The workflow runs `flutter create` in a temporary directory with project name `focusdeck` and organization `com.focusdeck`, then uses `rsync --ignore-existing` to copy only missing Android and iOS scaffold files. The hand-written source, manifests, Gradle configuration, plist, storyboards, and icons always win. A potentially fragile hand-written `project.pbxproj` is deliberately avoided; Flutter's installed stable SDK supplies its matching Xcode project.

## Continuous integration artifacts

Pushes to `main` and manual workflow runs build two downloadable artifacts:

- `FocusDeck-Android-APK` contains `app-release.apk`.
- `FocusDeck-iOS-Unsigned-IPA` contains `FocusDeck.ipa`.

The IPA is **unsigned**. It cannot be installed directly and must be signed with the user's own Apple Developer identity and provisioning profile. No signing credentials are stored in this project.

`flutter analyze` is temporarily marked `continue-on-error` in the Android job as first-build safety because the project was authored in an environment without Flutter. The actual Android and iOS build steps are strict and will fail the workflow if compilation fails; analysis should become strict after the first successful CI feedback cycle.

## Tests

`test/plan_engine_test.dart` verifies deterministic rotation, time allocation, date-based change, and empty input behavior. `test/widget_test.dart` uses mocked shared preferences and verifies that the app opens on the Chinese today-plan interface.

## AI tools disclosure

Code was written with AI assistance from **Codex/GPT and Muse** during the official build window, then reviewed and tested by the student author. AI assistance was used for implementation, design iteration, and documentation; project decisions and submission responsibility remain with the student author.

## Roadmap

- Let students tune subject weights and daily available minutes in the UI.
- Add optional reminders and an export/import backup.
- Add accessibility and larger-text testing on physical devices.
- Replace demo signing with documented production signing for a public release.
