# FocusDeck 1.1.0+2

FocusDeck is a bilingual Flutter study planner for the Cosmo Hacks 2026 Middle/High School division, built around the theme **Tech for Student & Community Life**.

## Start with today’s plan

1. Choose China, United States, United Kingdom or Other. Pick a book, then select a grade and one or more subjects. The app draws the covers in Flutter using title, edition, color and linework. All chapters are editable.
2. On **Today**, tap the countdown to set the exam date, available minutes and subject weights. The fictional starter exam is three weeks away with 90 minutes a day. Progress starts at zero.
3. Use **Add task** or the pencil on a task to set its title, minutes, subject and position. The arrows move it up or down. The daily total includes your edits, even when they take you over budget.
4. Tap a task to focus. After a five-minute break, check it off if you finished it. **Manage chapters** lets you add, rename, delete or complete whole chapters independently of individual tasks.
5. Open **Focus** to start 15, 25 or 45 minutes immediately. Choosing a subject is optional. Pause, resume, finish early or skip the break. **Progress** shows seven days of focus, lifetime minutes, completed tasks and your streak.

The top-right three-dot menu opens **Settings**. China defaults to Chinese and other regions default to English. Tap **Language** to switch. Book titles, chapter names and your own text keep their original language.

## How scheduling works

The automatic plan divides the daily budget by subject weight (1–5), rotating subjects when time is short. It interleaves unfinished chapters and increases the number of rounds as the exam approaches. The maximum automatic session drops from 45 to 30 minutes in the last week and to 20 in the final three days.

Task edits, order and deletions apply to the current day. A new plan takes over at local midnight. Chapter changes, exam settings, focus history and completion records persist. A running timer recovers from saved timestamps after a restart. Pauses and breaks are excluded, and focus across midnight is credited to the corresponding dates.

The interface uses a liquid-glass header, floating navigation, a drawn calendar and a focus dial. The task list keeps its controls and text on simple surfaces.

## Curriculum and sources

The catalog covers grades or years 7–9. It contains 20 book and framework entries across four regions, with 301 chapter or topic entries counted across grades. The outlines are starting points. Check the edition and adjust them to your class.

| Region | Coverage | Source and scope |
| --- | --- | --- |
| China | Mathematics, 人教版 | 29 chapters, grades 7–9, both volumes per grade. [Mathematics directory](https://www.renjiaoshe.com/chuzhongshuxue.html) |
| China | English, 译林版 | 44 units, grades 7–9, grouped by semester. [English directory](https://www.renjiaoshe.com/yingyu/yilinban/) |
| China | Physics, 苏科版 | 18 chapters in grades 8–9. Grade 7 has three original introductory topics because this series starts in grade 8. [Physics directory](https://www.renjiaoshe.com/wuli/sukeban/) |
| China | Six additional subjects | Original editable frameworks for Chinese, history, geography, biology, chemistry and civics. |
| United States | Mathematics and English language arts | Suggested topics based on Common Core [mathematics](https://www.thecorestandards.org/Math/) and [ELA](https://www.thecorestandards.org/ELA-Literacy/). Grade 9 uses selected high school standards. |
| United Kingdom | Maths, English, science, history and geography | [England’s National Curriculum](https://www.gov.uk/government/collections/national-curriculum), [Key Stage 3](https://www.gov.uk/national-curriculum/key-stage-3-and-4). FocusDeck suggests the year groupings. Other UK nations have separate curricula. |
| Other | Mathematics, language arts, science and social studies | Original generic frameworks for adaptation to local courses. |

The three Chinese textbook series follow the 2011 curriculum editions. Newer editions may differ. The catalog contains titles and source notes only. All cover designs are original.

## Optional catalog updates and privacy

The app works offline. It stores settings, chapters, tasks, progress and timer state locally using shared preferences. There are no accounts or analytics. The only optional network request downloads the catalog. Study records stay on the device.

- The bundled [asset](assets/curriculum.json) and [hosting copy](curriculum/focusdeck-curriculum.json) must be byte-identical. Edit the asset, then run `cp assets/curriculum.json curriculum/focusdeck-curriculum.json`.
- Serve the hosting copy directly over HTTPS as UTF-8 JSON. Set **Settings → Curriculum URL** or configure `defaultCurriculumUrl` in [lib/curriculum.dart](lib/curriculum.dart) for a US deployment. The default is empty. Clearing the field disables downloads.
- At startup the app opens the last valid catalog for that URL or the bundled copy, then refreshes in the background. The request has an eight-second timeout and a 1 MiB limit. Redirects, failed downloads and invalid documents leave the local catalog available.
- The version 1 schema requires `regions` with `CN`, `US`, `UK` and `OTHER` arrays. Each book needs a region-unique `id` and `name`, an `edition`, a `source` note and a `grades` map with nonempty title lists for `7`, `8` and `9`.
- Downloads update the book picker. Existing courses remain independent so personal edits survive. **Settings → Courses** lets you explicitly replace subjects, chapters and today’s edits after confirmation. Exam settings and past activity are retained.

## Development

Use Flutter 3.44 or later and Dart 3.12 or later within Dart 3. Run the checks from the repository root.

```bash
flutter pub get
flutter test
flutter analyze --no-fatal-infos
```

Tests cover chapter scheduling, timer recovery, legacy data, daily edits, catalog parity and fallback, onboarding, language switching and narrow screens. The SDK Material and Cupertino imports support Flutter 3.44 and produce informational deprecation notices on Flutter 3.50.

The repository omits generated Gradle wrappers and the Xcode project. To fill in the Android scaffold and build a demo APK locally, use a fresh temporary project.

```bash
flutter create --platforms=android --project-name focusdeck --org com.focusdeck /tmp/focusdeck_scaffold
rsync -a --ignore-existing /tmp/focusdeck_scaffold/android/ android/
flutter pub get
flutter build apk --release
```

The demo APK uses debug signing. Use a private release key before distribution. The [build workflow](.github/workflows/build.yml) builds Android on pushes to main. The unsigned iOS artifact requires a manual workflow run and separate signing.

## AI disclosure

The student project used Codex/GPT and Muse for development, design iteration and documentation. Codex also assisted with the planner, original cover widgets, curriculum outlines, translations and tests in this update. Scheduling runs locally with deterministic Dart rules. The app does not call an AI service.
