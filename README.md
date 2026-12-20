# FocusDeck

FocusDeck is a mobile exam-review planner for all middle-school and high-school students preparing for any important exam. Students define the exam name, date, daily available time, subjects, and each subject's weight. FocusDeck turns those choices into a practical daily plan, connects each task to a guided focus loop, schedules spaced mistake review, and tracks progress locally.

This project was created for the **Cosmo Hacks 2026 Middle/High School division** under the theme **Tech for Student & Community Life**.

## Core experience

The primary demo narrative is one stateful loop rather than a collection of disconnected tools:

1. Choose a task from 今日计划.
2. Start 番茄钟专注 with that task's subject and topic attached.
3. At the natural end—or after 提前结束—save the actual focus minutes and open 记录这节的错题 with the subject prefilled.
4. Save or skip the mistake, then take an adjustable five-minute break.
5. When the break ends, review due mistakes one at a time from the spaced-review queue; reveal the correct idea, then mark 记住了 or 还不熟.
6. Finish the loop to check off the bound task automatically, refresh today's completion rate, and return to 今日计划.

The bottom navigation remains available for free browsing. Exiting a loop resets its transient phase cleanly, while any focus minutes already recorded stay in today's progress.

## Features

- **User-defined exam setup:** edit the exam name and date, daily available minutes, and an arbitrary subject list with 1–5 weights. The neutral starting subjects are 语文、数学、英语、物理、化学、历史 and remain fully editable.
- **Weighted daily plan:** deterministic daily tasks favor higher-weight subjects. Built-in topic banks cover 语文、数学、英语、物理、化学、生物、历史、地理、政治; custom subjects rotate through generic chapter review, practice, and mistake-review topics.
- **Connected focus loop:** task-bound 15/25/40-minute presets plus minute controls, partial-minute recording on early finish, a mistake prompt, break countdown, due-mistake queue, and automatic task completion.
- **Spaced mistake review:** persistent summaries and correct approaches follow a 1/3/7/14-day cadence. “还不熟” returns an item the next day.
- **Progress and streaks:** seven-day task completion, focus minutes, streak count, and a dependency-free bar chart.
- **Local-first storage:** settings and user activity are JSON-encoded in `shared_preferences`, with safe example fallbacks if stored data is corrupt.
- **Restrained native-style interface:** liquid-glass header and navigation capsules, grouped rows, hairline dividers, system typography, and a single deep-green `#1F7A4D` accent keep information dense and legible.

## Interface design

The visual system uses translucent white surfaces, moderate background blur, one-pixel highlight borders, and capsule geometry for the floating page headers and bottom navigation. Content scrolls behind both glass bars. Only prominent surfaces use `BackdropFilter`; repeated task and mistake rows use lightweight translucent fills and hairlines to avoid stacking blur work in long Android lists. There are no decorative glow blobs, purple gradients, emoji icons, or piles of identical cards.

## Demo data and privacy

The first launch uses the fictional exam name **期末考试（示例）** with a date computed about three weeks from the current day. Bundled mistakes and six prior progress records are fictional and labeled as examples in the app; they do not describe a real student.

FocusDeck has no account system, network service, analytics, or bundled credentials. Version 1 data remains on the device.

## Tech stack

- Flutter and Dart, with one codebase for Android and iOS
- Material 3
- `shared_preferences` as the only runtime package
- Pure Dart plan-generation logic with unit tests
- GitHub Actions release builds

The supported baseline is Dart `>=3.4.0 <4.0.0` and Flutter `>=3.27.0`. This Flutter baseline supports the `Color.withValues(alpha:)` API used throughout the interface.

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

The checked-in Android release configuration uses debug signing so CI can produce a hackathon demo APK without secrets. Use a private release keystore before publishing to an app store.

## Platform scaffold fill-in

Flutter-generated projects contain generated or binary files that should not be recreated by hand. In particular, this repository intentionally omits:

- `android/gradlew`, `android/gradlew.bat`, and `android/gradle/wrapper/gradle-wrapper.jar`
- `android/local.properties`
- `ios/Runner.xcodeproj` and the generated iOS Flutter configuration

The workflow runs `flutter create` in a temporary directory with project name `focusdeck` and organization `com.focusdeck`, then uses `rsync --ignore-existing` to copy only missing Android and iOS scaffold files. The hand-written source, manifests, Gradle configuration, plist, storyboards, and icons always win. A potentially fragile hand-written `project.pbxproj` is deliberately avoided; Flutter's installed stable SDK supplies its matching Xcode project.

## Continuous integration artifacts

Every push to `main` builds only the Android artifact. The `FocusDeck-Android-APK` artifact contains `app-release.apk`; a push never queues a macOS runner.

iOS is the final, manual build step. In GitHub, open **Actions → Build mobile apps → Run workflow** to trigger `workflow_dispatch`. That manual run builds Android and then the `FocusDeck-iOS-Unsigned-IPA` artifact containing `FocusDeck.ipa`.

The IPA is **unsigned**. It cannot be installed directly and must be signed by the user with their own Apple Developer identity and provisioning profile. No signing credentials are stored in this project.

`flutter analyze` remains `continue-on-error` in the Android job as first-build safety because the project was authored in an environment without Flutter. The actual Android and iOS build steps are strict and fail the workflow if compilation fails; analysis should become strict after the first successful CI feedback cycle.

## Tests

`test/plan_engine_test.dart` verifies deterministic rotation, complete time allocation, date-based changes, empty inputs, custom-subject fallback topics, and weight-sensitive scheduling. `test/widget_test.dart` uses mocked shared preferences and verifies the generic exam setup and today-plan interface.

## AI tools disclosure

Code was written with AI assistance from **Codex/GPT and Muse** during the official build window, then reviewed and tested by the student author. AI assistance was used for implementation, design iteration, and documentation; project decisions and submission responsibility remain with the student author.

## Roadmap

- Add optional reminders and an export/import backup.
- Add accessibility and larger-text testing on physical devices.
- Replace demo signing with documented production signing for a public release.
