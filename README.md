# FocusDeck 1.2.10+13

FocusDeck is a bilingual Flutter study planner for the Cosmo Hacks 2026 Middle/High School division, built around the theme **Tech for Student & Community Life**.

## Start with today’s plan

1. Choose a [country or region](#curriculum-and-sources). Pick a book or outline, then select a grade and one or more subjects. The app draws the covers in Flutter using title, edition, color and linework. The chapter count updates as you choose subjects. Check or edit the exam date and daily study time above **Create my plan**. Tap the button to add editable chapters and open Today.
2. Tap **Start focus** on the highlighted task. After the break, **Mark done** checks off that task. For a linked chapter, choose **Finished** to complete the chapter too, or **Skip** to keep it in rotation. You can skip the five-step guide at any point. If you skipped course selection, **Choose courses** on Today opens it again. Free focus also works with no subjects.
3. On **Today**, tap the countdown to set the exam date, available minutes and subject weights. The fictional starter exam is three weeks away with 90 minutes a day. Progress starts at zero.
4. Use **Add task** or the pencil on a task to set its title, minutes, subject and position. The arrows move it up or down. Today shows any minutes over budget. **Rebalance auto tasks** shortens or removes unfinished automatic tasks from the end of the list. If manual and completed tasks alone exceed the budget, the warning shows the remaining excess.
5. **Manage chapters** lets you add, rename, delete or complete whole chapters independently of individual tasks.
6. Open **Focus** to start 15, 25 or 45 minutes immediately. Choosing a subject is optional. Pause, resume, finish early or skip the break. **Progress** shows seven days of focus, lifetime minutes, completed tasks, your streak and chapter coverage for each subject.

The top-right three-dot menu opens **Settings**. China defaults to Chinese and other regions default to English on first setup. Switch language during setup or tap **Language** in Settings. Replacing courses keeps your chosen interface language. Book titles, chapter names, source notes and your own text keep their original language.

New installations and upgrades without a saved guide version start at country selection. A recovered timer takes priority until you leave it. Completing course setup or skipping the guide prevents automatic restarts. Use **Settings → Replay guide** to start again. Replacing an existing plan requires confirmation. Skipping keeps the current courses and edits.

## Accessibility

Flutter widget tests cover setup, Today, focus and break timers, and Progress in English and Chinese at 130% text size on a simulated 320 × 640 screen. They check for layout overflow, labeled tap targets and the iOS minimum target size of 44 × 44 logical pixels. Physical-device accessibility testing is still pending.

## How scheduling works

The automatic plan divides the daily budget by subject weight (1–5), rotating subjects when time is short. Each subject advances only when scheduled, covering its remaining chapters before repeating any. The planner increases the number of rounds as the exam approaches. The maximum automatic session drops from 45 to 30 minutes in the last week and to 20 in the final three days.

At local midnight, unfinished tasks you added appear on the new plan as **Carried over**. Completed manual tasks, changes to automatic tasks, custom ordering and deletions stay with the previous day. Chapter changes, exam settings, focus history and completion records persist. A running timer recovers from saved timestamps after a restart. Pauses and breaks are excluded, and focus across midnight is credited to the corresponding dates.

The first timer start requests notification permission on Android 13+ and iOS. Both the focus and break deadlines are scheduled locally. Pausing cancels pending alerts and resuming schedules the remaining time. Foreground sound and vibration work independently of notification permission, subject to device settings. Android uses an inexact alarm when exact alarm access is unavailable, so a sleeping device may deliver an alert late.

## Liquid glass and device validation

The floating header and bottom tabs each share one clipped filter across their controls. A menu or sheet grip samples the backdrop only while the controls behind it are solid. Course creation, editors, tasks, chapters and statistics use opaque surfaces.

| Tier | Rendering | When used |
| --- | --- | --- |
| L3 | A single sigma-4 prefilter feeds the [lens shader](shaders/liquid_glass.frag). A thinner tint near the rim reveals up to 11 logical pixels of inward displacement, color dispersion and directional highlights. | Default when shader filters are available |
| L2 | Blur, saturation, painted rim and sheen | Unsupported backend, shader loading or failure, or Android battery saver |
| L1 | Solid fill and hairline | High contrast, **Transparent controls** switched off or another route in front |

Battery saver is checked at launch and on resume. Slow frames and window size no longer lower the tier. Pressing a control shrinks its foreground by 2% and slightly brightens fixed highlights. Refraction and tint stay constant. Reduced motion limits press scaling and shortens sheet transitions. Glass follows system brightness independently of the paper-colored content.

The lens converts physical pixels to logical coordinates at paint time. The minimum Flutter SDK already [normalizes GLES render targets](https://github.com/flutter/flutter/pull/186556). All three color samples use the same top-down coordinate system. The offscreen Impeller test checks a translated capsule at 2× pixel density. Physical Android checks for Vulkan and GLES, including frame pacing, rotation and keyboard changes, remain pending.

## Curriculum and sources

The catalog has **16 region choices, 78 subject outlines and 3,647 chapter or topic entries** across 440 subject and grade combinations. Each regional book or framework counts as one subject. China, the United States, the United Kingdom and Other cover grades or years 7–9. The other regions include both lower and upper secondary options. Grades count years of schooling, with the local stages explained during setup.

The setup labels reflect each book and update for the selected grade. A partially verified directory still includes suggested topics. The book-level `sourceLevel` describes the whole outline. A `verified-outline` cites a published directory or curriculum standard. FocusDeck selects practice topics and suggests year groupings for standards-based outlines. A `framework` contains original study suggestions and may include a separately checked volume. Only the titles and order within a `verified` volume have been checked against its cited directory. The remaining entries inherit the book's level.

| Region | Coverage | Source and scope |
| --- | --- | --- |
| China | Mathematics, 苏科版 | 27 chapters across 七上、七下、八上、八下 and 九下. 九上 remains a study framework. |
| China | Mathematics, 人教版 | Retained the 2011-standard [29-chapter outline](https://www.renjiaoshe.com/chuzhongshuxue.html), with [grade 9 second volume](https://www.pep.com.cn/products/jc/czjks/201602/t20160228_1258442.shtml) checked against the publisher. |
| China | English, 译林版 | 44 numbered units across all six volumes for grades 7–9. Projects and appendices are excluded. |
| China | Physics, 苏科版 | 18 chapters across all four volumes for grades 8–9. Grade 7 provides introductory practice. |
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

### British Columbia mathematics check

All 48 practice topics in Canada's `verified-outline` for mathematics were checked against six provincial courses. [Mathematics 7](https://curriculum.gov.bc.ca/curriculum/mathematics/7/core) covers conversions between fractions and percents. [Mathematics 8](https://curriculum.gov.bc.ca/curriculum/mathematics/8/core) covers unit prices and theoretical probability for two independent events. [Mathematics 9](https://curriculum.gov.bc.ca/curriculum/mathematics/9/core) covers interpolation. The outline now places slope and factoring trinomials of the form x² + bx + c in [Foundations of Mathematics and Pre-calculus 10](https://curriculum.gov.bc.ca/curriculum/mathematics/10/foundations-of-mathematics-and-pre-calculus). [Pre-calculus 11](https://curriculum.gov.bc.ca/curriculum/mathematics/11/pre-calculus) specifies inequalities in one variable, and [Pre-calculus 12](https://curriculum.gov.bc.ca/curriculum/mathematics/12/pre-calculus) includes zeros of polynomial functions. FocusDeck supplies the wording and order of the exercises.

### Chinese textbook checks

The three series have **15 of 16 volumes and 89 chapter or unit titles** verified. The [2024 national textbook list](https://www.moe.gov.cn/srcsite/a26/s8001/202408/W020240805496325238752.pdf) identifies the series revised for the 2022 standards. Each volume's `edition` gives the series year and the relevant school term or public listing year. The 2026 listings for mathematics and English 九下 establish the chapter or unit order only. Their print dates remain unconfirmed.

The [revised mathematics 七上 directory](https://www.jiaocaixiazai.com/book/01e365c7-9178-4155-8640-c862c5eff5e6.html) and [second listing](https://www.kebenwang.cn/book/1821) support the corrections to chapters 1, 5 and 6.

**苏科版数学九上 remains a framework.** Jiangsu Phoenix Science and Technology Press supplied the [revised volume on the national Smart Education platform](https://basic.smartedu.cn/tchMaterial/detail?contentType=assets_document&contentId=bd633723-cfca-47c7-bea3-7496e1648a91&catalogType=tchMaterial&subCatalog=tchMaterial). The [copyright page](https://r3-ndr.ykt.cbern.com.cn/edu_product/esp/assets/bd633723-cfca-47c7-bea3-7496e1648a91.t/zh-CN/1788138639250/transcode/image/3.jpg) gives ISBN 978-7-5713-6315-4 and leaves the print date blank. The three contents pages show the following order.

| Contents page | Chapter titles in print order |
| --- | --- |
| [First](https://r2-ndr.ykt.cbern.com.cn/edu_product/esp/assets/bd633723-cfca-47c7-bea3-7496e1648a91.t/zh-CN/1788138639250/transcode/image/6.jpg) | 第1章 一元二次方程 → 第2章 反比例函数 |
| [Second](https://r3-ndr.ykt.cbern.com.cn/edu_product/esp/assets/bd633723-cfca-47c7-bea3-7496e1648a91.t/zh-CN/1788138639250/transcode/image/7.jpg) | 第3章 圆 → 第4章 数据的集中趋势和离散程度 |
| [Third](https://r1-ndr.ykt.cbern.com.cn/edu_product/esp/assets/bd633723-cfca-47c7-bea3-7496e1648a91.t/zh-CN/1788138639250/transcode/image/8.jpg) | 第5章 等可能条件下的概率 |

[教习网](https://www.51jiaoxi.com/books/3002581/) agrees with this sequence. A [2026 teaching plan](https://www.renrendoc.com/paper/535577374.html) puts 反比例函数 first and 一元二次方程 second, with the same chapters 3–5. Both are third-party teaching resources. The [Phoenix series page](https://service.ppm.cn/education/textbook/detail?id=41198) and [national list, page 3](https://www.moe.gov.cn/srcsite/a26/s8001/202408/W020240805496325238752.pdf#page=3) identify editor 鲍建生 and the publisher but give no chapter order. The publisher's preview is one authoritative source. The six practice topics before 九下 stay at `framework` until a second independent authoritative directory confirms all five titles in order.

All three books retain `framework`. Each checked record in the [catalog](assets/curriculum.json) lists its `grade`, `term`, zero-based `offset` into that grade's list, `count`, `edition`, `source` and `sourceUrls`. The current records each cite at least two matching sources. Run `flutter test test/curriculum_test.dart` to check the title sequences, volume boundaries, source metadata, region coverage and byte parity.

## Optional catalog updates and privacy

The app works offline. It stores settings, chapters, tasks, progress and timer state locally using shared preferences. There are no accounts or analytics. The only optional network request downloads the catalog. Study records stay on the device.

- The bundled [asset](assets/curriculum.json) and [hosting copy](curriculum/focusdeck-curriculum.json) must be byte-identical. Edit the asset, then run `cp assets/curriculum.json curriculum/focusdeck-curriculum.json`.
- The [default curriculum URL](https://yiregin.go.altare.global/curriculum/focusdeck-curriculum.json) applies to new installs and previously empty settings. Use **Settings → Curriculum URL** to enter another direct HTTPS link to UTF-8 JSON. Clearing and saving the field now explicitly disables downloads across restarts.
- At startup the app opens the last valid catalog for that URL or the bundled copy, then refreshes in the background. The request has an eight-second timeout and a 1 MiB limit. Redirects, failed downloads and invalid documents leave the local catalog available.
- Version 1 requires a `regions` array per code and a matching note in `regionSources` for every [supported region](lib/curriculum.dart). The codes are `CN`, `US`, `UK`, `CA`, `AU`, `DE`, `FR`, `JP`, `KR`, `BR`, `MX`, `ID`, `PK`, `NG`, `RU` and `OTHER`. Each book needs a region-unique `id` and `name`, an `edition`, a `source` note, a `sourceLevel` and a `grades` map with a nonempty title list for each supported year. Older four-region caches fall back to the bundled catalog.
- Downloads update the book picker. Existing courses remain independent so personal edits survive. **Settings → Courses** lets you explicitly replace subjects, chapters and today’s edits after confirmation. Exam settings and past activity are retained.

## Development

Use Flutter 3.47 or later and Dart 3.13 or later within Dart 3. The UI uses the standalone Material and Cupertino packages. Run the checks from the repository root.

```bash
flutter pub get
flutter test
flutter test --enable-impeller test/glass_test.dart
flutter analyze
```

Tests cover chapter scheduling, timer recovery, legacy data, daily edits, catalog parity and fallback, onboarding, language switching and narrow screens. Glass tests also cover power detection, asset failure, high contrast, small screens, filter count, sampling direction and edge refraction.

The repository omits generated Gradle wrappers and the Xcode project. To fill in the Android scaffold and build a demo APK locally, use a fresh temporary project.

```bash
flutter create --platforms=android --project-name focusdeck --org com.focusdeck /tmp/focusdeck_scaffold
rsync -a --ignore-existing /tmp/focusdeck_scaffold/android/ android/
flutter pub get
flutter build apk --release
```

Release builds use a private key when all four environment variables are set (`ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`). Otherwise they use debug signing. The [build workflow](.github/workflows/build.yml) builds Android on pushes to main. For CI, provide the keystore as the `ANDROID_KEYSTORE_BASE64` secret and set the three password and alias secrets using the same names as the environment variables. The runner decodes the keystore into its temporary directory. The unsigned iOS artifact requires a manual workflow run and separate signing.

## AI disclosure

The student project used Codex/GPT and Muse for development, design iteration and documentation. Codex also assisted with the planner, original cover widgets, curriculum outlines, translations and tests in this update. Scheduling runs locally with deterministic Dart rules. The app does not call an AI service.
