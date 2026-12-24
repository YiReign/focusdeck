# FocusDeck

*Turn textbook chapters into today’s study plan and start your first focus session with one tap.*

## Inspiration

Imagine you have 90 minutes to study and three weeks until an exam. You open your math book. Should you start with irrational numbers, practice square roots, or spend the first ten minutes copying chapter titles into a planner?

For the Cosmo Hacks theme **Tech for Student & Community Life**, I wanted to make that first decision easier. My goal was for a student to open a plan, see one specific topic and know how much time to spend on it.

## What it does

FocusDeck is a study planner in English and Chinese. Choose a region, book or outline, grade and subjects. Small labels show which directories have been checked and which topics are suggestions. Confirm the exam date and daily study time before creating the plan. You can edit every chapter.

On **Today**, move a math exam from three weeks away to three days away. With eight unfinished chapters and 90 minutes to study, two 45-minute sessions become five 18-minute sessions. The shorter sessions bring more topics into today's plan. You can also change subject priorities, reorder tasks or edit their length.

Suppose your teacher adds ten minutes of flashcards. Today shows exactly how far over budget you are. Tap **Rebalance auto tasks** to shorten or remove unfinished automatic tasks, starting at the end of the list. Your own tasks and completed work stay intact. If those alone exceed the budget, the remaining excess stays visible. Unfinished tasks you added carry over to the next day.

Tap **Start focus** on a task. A sound and vibration signal the end of each focus session and break while the app is open. With permission, local notifications can also reach the lock screen. After studying, tap **Mark done** and decide whether you finished the linked chapter. **Progress** shows chapter coverage for each subject alongside seven days of focus time, total minutes, completed tasks and your streak.

## How we built it

I built FocusDeck during the Cosmo Hacks 2026 competition window as a solo entrant in the Middle/High School division. One Flutter codebase targets Android and iOS. Dart rules build the daily plan on the device. For example, the longest automatic session drops from 45 minutes to 30 in the last week and 20 in the final three days.

The app stores settings, tasks, chapters, progress and timer state on the device using shared preferences. At startup, the course picker opens from the last valid cache or the built-in catalog. FocusDeck checks [the curriculum sync URL](https://yiregin.go.altare.global/curriculum/focusdeck-curriculum.json) in the background. Students can change the URL or disable downloads in Settings. Valid updates refresh the picker and leave existing courses and edits alone. Study records stay on the device. There are no accounts or analytics.

I used a fragment shader to bend the view along the edges of the liquid-glass header and tabs. The controls can fall back to blur with a painted rim or to a solid fill. Tasks and charts stay on opaque surfaces for readability.

## Challenges we ran into

**Keeping every chapter in rotation.** Changing a subject's weight or moving the exam could leave a chapter waiting while others repeated. The planner now remembers which chapters it scheduled for each subject. It picks unseen material first, then returns to the least recently scheduled unfinished chapters.

**Tracing chapter sources across 16 region choices.** A curriculum standard can describe a skill without saying which chapter teaches it. In one Chinese math volume, two sources even disagreed about the first chapter. I kept those topics as suggestions and recorded the evidence separately for each checked volume.

**Making the labels precise.** A `framework` contains original study suggestions. A `verified-outline` cites a published directory or curriculum standard, and FocusDeck may still suggest topics and year groupings. A `verified` volume means its titles and order were checked against the cited directory. Across three Chinese textbook series, those checks cover 15 of 16 volumes and 89 chapter or unit titles. All three series retain the `framework` label at book level.

**Fitting large text on small screens.** Longer labels left less room for the timer and buttons. I used scrollable layouts and tested both languages at 130% text size on a simulated 320 × 640 screen. The tests check for overflow, labeled controls and tap targets at least 44 × 44 logical pixels.

**Keeping controls readable.** If the shader fails to load, the header and tabs fall back to blur with a painted rim. High contrast uses solid controls. Frame times never trigger an automatic downgrade. Physical tablet testing is still pending.

## Accomplishments

- A student can go from choosing a course to starting a timed task without typing a single chapter title.
- The offline catalog includes 78 subject outlines and 3,647 chapter or topic entries. Students can adapt them to their classes.
- The timer can recover after an app restart and split a late-night session across the correct dates. Pauses and breaks stay out of the totals. The countdown uses the session deadline, so disabling system animations keeps the same study time.

## What we learned

A timer can tell how long someone studied. Only the student knows whether they finished the work. That’s why FocusDeck asks before checking off a task. I also learned that a source label is most useful when it tells students exactly which parts of an outline they may need to adjust.

## What’s next

I plan to check the remaining disputed math volume against a reliable directory, test large text and touch controls on physical devices, and check the glass effect on a tablet during rotation and split-screen use.

## AI-use disclosure

I’m disclosing all AI use for this project under the competition rules. Under my direction, AI coding assistants, including Muse and Codex/GPT models, helped write code, tests and documentation. They also helped with design revisions, curriculum outlines and translations. FocusDeck builds study plans locally and does not call an AI service. All student data in the demo is fictional.

[View FocusDeck on GitHub](https://github.com/YiReign/focusdeck)
