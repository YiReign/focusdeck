# FocusDeck 1.1.0+2

FocusDeck is a bilingual Flutter study planner for the Cosmo Hacks 2026 Middle/High School division, built around the theme **Tech for Student & Community Life**.

## Start with today’s plan

1. Choose a [country or region](#curriculum-and-sources). Pick a book or outline, then select a grade and one or more subjects. The app draws the covers in Flutter using title, edition, color and linework. All chapters are editable.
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

The catalog has **16 region choices, 78 subject outlines and 3,650 chapter or topic entries** across 440 subject and grade combinations. Each regional book or framework counts as one subject. China, the United States, the United Kingdom and Other cover grades or years 7–9. The other regions include both lower and upper secondary options. Grades count years of schooling, with the local stages explained during setup.

The book-level `sourceLevel` describes the whole outline. A `verified-outline` cites a published directory or curriculum standard. FocusDeck selects practice topics and suggests year groupings for standards-based outlines. A `framework` contains original study suggestions and may include a separately checked volume. Only the titles and order within a `verified` volume have been checked against its cited directory. The remaining entries inherit the book's level.

| Region | Coverage | Source and scope |
| --- | --- | --- |
| China | Mathematics, 苏科版 | Six chapters from the [grade 7 first volume](https://www.kebenwang.cn/book/1834). |
| China | Mathematics, 人教版 | Retained the 2011-standard [29-chapter outline](https://www.renjiaoshe.com/chuzhongshuxue.html), with [grade 9 second volume](https://www.pep.com.cn/products/jc/czjks/201602/t20160228_1258442.shtml) checked against the publisher. |
| China | English, 译林版 | Eight units from the [grade 7 first volume](https://www.kebenwang.cn/book/524). [Second directory](https://www.cozylingo.com/content/wxt_761) confirms the spelling of “School days” and punctuation. |
| China | Physics, 苏科版 | Five chapters from the [grade 8 first volume](https://www.kebenwang.cn/book/1827), revised for the 2022 standards. Grade 7 provides introductory practice. |
| China | Six additional subjects | Original editable frameworks for Chinese, history, geography, biology, chemistry and civics. |
| United States | Mathematics and English language arts | Suggested topics based on Common Core [mathematics](https://www.thecorestandards.org/Math/) and [ELA](https://www.thecorestandards.org/ELA-Literacy/). Grade 9 uses selected high school standards. |
| United Kingdom | Maths, English, science, history and geography | [England’s National Curriculum](https://www.gov.uk/government/collections/national-curriculum), [Key Stage 3](https://www.gov.uk/national-curriculum/key-stage-3-and-4). FocusDeck suggests the year groupings. Other UK nations have separate curricula. |
| Canada | Grades 7–12 | Curricula vary by province and territory. [British Columbia Mathematics](https://curriculum.gov.bc.ca/curriculum/mathematics) provides one pathway through Pre-calculus 12. |
| Australia | Years 7–12 | [ACARA Australian Curriculum](https://www.australiancurriculum.edu.au/f-10-curriculum/f-10-curriculum-overview/). Senior courses vary by state and territory. |
| Germany | Years 5–13 | [KMK Bildungsstandards](https://www.kmk.org/bildungsministerkonferenz/bildungsthemen/bildungsstandards.html). The Länder and school types determine course sequences. History is a FocusDeck suggestion. |
| France | Grades 6–12 | Programmes officiels for [collège](https://www.education.gouv.fr/les-programmes-du-college-470408) and suggested lycée pathways. |
| Japan | Grades 7–12 | [MEXT Course of Study](https://www.mext.go.jp/a_menu/shotou/new-cs/idea/), with three years each of lower and upper secondary. |
| South Korea | Grades 7–12 | [2022 revised national curriculum](https://www.moe.go.kr/boardCnts/viewRenew.do?boardID=141&boardSeq=93458&lev=0&m=040401&opType=N&s=moe), middle and high school. |
| Brazil | Grades 6–12 | [BNCC](https://basenacionalcomum.mec.gov.br/a-base), final years of ensino fundamental and three years of ensino médio. |
| Mexico | Grades 7–12 | SEP [Phase 6](https://educacionbasica.sep.gob.mx/wp-content/uploads/2024/06/Programa_Sintetico_Fase_6.pdf) and [MCCEMS](https://dgb.sep.gob.mx/storage/recursos/marco-curricular-comun/XFVjVjC2r1-Documento-base-MCCEMS.pdf). |
| Indonesia | Grades 7–12 | Kurikulum Merdeka, phases D–F. [Mathematics outcomes](https://repositori.kemendikdasmen.go.id/33608/1/5.%20Final%20Panduan%20Mata%20Pelajaran%20Matematika_12_09_2025_Revisi%203.pdf) are grouped by phase. FocusDeck suggests years. |
| Pakistan | Grades 6–12 | National Curriculum of Pakistan, including [middle school history](https://ncc.gov.pk/Detail/MmU0N2ZkZGQtYjhhZi00OTNmLWIzMDEtNWI1NDY3MTM4NGYw) and [secondary subject groups](https://ncc.gov.pk/Detail/YmFhODM2NTQtMmI1Mi00MGE5LWE3YTUtNTM4Y2U3ZGY4OGJi). |
| Nigeria | Grades 7–12 | [NERDC curriculum offerings](https://nerdc.gov.ng/content_manager/Press%20Release%20On%20New%20FG%20Curriculum.pdf), JSS 1–3 and SSS 1–3. |
| Russia | Grades 5–11 | FGOS and federal programmes, including mathematics for [grades 5–9](https://edsoo.ru/wp-content/uploads/2025/07/2025_ooo_frp_matematika-5-9_baza.pdf) and [grades 10–11](https://edsoo.ru/wp-content/uploads/2025/07/2025_soo_frp_matematika_10_11_baz.pdf). |
| Other | Mathematics, language arts, science and social studies | Original generic frameworks for adaptation to local courses. |

The 12 expanded regions include mathematics, science, English and history or social studies. Germany, France, Japan, South Korea, Brazil, Mexico, Indonesia, Pakistan and Russia also have a separate local language outline. Senior science combines topics from multiple courses. Students can remove topics outside their chosen track.

The three first volumes above follow the 2025 public listings. Each record in a book's optional `volumes` array identifies the `grade`, `term`, zero-based `offset` into that grade's list and `count` of checked entries. Checked volumes and verified outlines carry a short `source` note and a `sourceUrls` array. Run `flutter test test/curriculum_test.dart` to check the titles, source metadata, region coverage and byte parity.

## Optional catalog updates and privacy

The app works offline. It stores settings, chapters, tasks, progress and timer state locally using shared preferences. There are no accounts or analytics. The only optional network request downloads the catalog. Study records stay on the device.

- The bundled [asset](assets/curriculum.json) and [hosting copy](curriculum/focusdeck-curriculum.json) must be byte-identical. Edit the asset, then run `cp assets/curriculum.json curriculum/focusdeck-curriculum.json`.
- Serve the hosting copy directly over HTTPS as UTF-8 JSON. Set **Settings → Curriculum URL** or configure `defaultCurriculumUrl` in [lib/curriculum.dart](lib/curriculum.dart) for a US deployment. The default is empty. Clearing the field disables downloads.
- At startup the app opens the last valid catalog for that URL or the bundled copy, then refreshes in the background. The request has an eight-second timeout and a 1 MiB limit. Redirects, failed downloads and invalid documents leave the local catalog available.
- Version 1 requires a `regions` array per code and a matching note in `regionSources` for every [supported region](lib/curriculum.dart). The codes are `CN`, `US`, `UK`, `CA`, `AU`, `DE`, `FR`, `JP`, `KR`, `BR`, `MX`, `ID`, `PK`, `NG`, `RU` and `OTHER`. Each book needs a region-unique `id` and `name`, an `edition`, a `source` note, a `sourceLevel` and a `grades` map with a nonempty title list for each supported year. Older four-region caches fall back to the bundled catalog.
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
