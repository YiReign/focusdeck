import 'package:material_ui/material_ui.dart';

import '../deck.dart';
import '../study.dart';
import 'design.dart';
import 'settings.dart';
import 'editors.dart';
import 'guide.dart';
import 'setup.dart';

class TodayPage extends StatelessWidget {
  const TodayPage(this.deck, {super.key});

  final Deck deck;

  @override
  Widget build(BuildContext context) {
    Future<void> toggle(StudyTask task) async {
      deck.toggle(task);
      if (!deck.isDone(task)) return;
      final chapter = deck.chapterFor(task);
      if (chapter == null || chapter.done) return;
      final finished = await confirm(
        context,
        context.tr('Finished this chapter?', '这一章学完了吗？'),
        chapter.title,
        context.tr('Finished', '学完了'),
        cancel: context.tr('Skip', '跳过'),
      );
      if (finished && context.mounted && !chapter.done) {
        deck.toggleChapter(chapter);
      }
    }

    final tasks = deck.tasks;
    final done = tasks.where(deck.isDone).toList();
    final duration = context.minutesLabel(tasks.plannedMinutes);
    final excess = tasks.overBudgetMinutes(deck.exam.minutes);
    final next =
        tasks
            .where((t) => t.id == deck.recentTaskId && !deck.isDone(t))
            .firstOrNull ??
        tasks.where((t) => !deck.isDone(t)).firstOrNull;
    final guiding = deck.guide && next != null;
    final recent = next != null && next.id == deck.recentTaskId;
    final noCourses = deck.exam.subjects.isEmpty;
    final rows = tasks.where((task) => !guiding || task != next);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: pageTitleInsets,
          child: Heading(
            context.tr('Today’s plan', '今日计划'),
            large: true,
            trailing: guiding
                ? PlainAction(context.tr('Skip', '跳过'), onTap: deck.skipGuide)
                : null,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${context.shortDate(deck.today)}  ${context.weekDay(deck.today)}',
          style: context.captionStyle,
        ),
        const SizedBox(height: 16),
        if (guiding) ...[
          GuideSteps(recent ? 4 : 3),
          const SizedBox(height: 14),
          Text(
            recent
                ? context.tr(
                    'Finished this task? Tap “Mark done”.',
                    '这项任务做完了吗？点「标为完成」打勾。',
                  )
                : context.tr(
                    'Your plan is ready. Tap “Start focus” to begin.',
                    '计划已生成。点「开始专注」，完成第一项任务。',
                  ),
            style: context.bodyStyle,
          ),
          const SizedBox(height: 12),
          Panel(child: _TaskRow(deck, next, true, toggle)),
        ] else if (tasks.isNotEmpty) ...[
          _Countdown(deck),
          const SizedBox(height: 16),
        ],
        if (tasks.isEmpty) ...[
          Panel(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  noCourses
                      ? context.tr(
                          'Choose a textbook to fill today’s plan with chapters.',
                          '选择一本教材，自动把章节排入今日计划。',
                        )
                      : context.tr(
                          'Add a task for today or reopen a chapter to review.',
                          '添加今日任务，或在管理章节中取消勾选要复习的章节。',
                        ),
                  style: context.bodyStyle,
                ),
                const SizedBox(height: 18),
                if (noCourses) ...[
                  ActionButton(
                    context.tr('Choose courses', '选择课程'),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(builder: (_) => SetupPage(deck)),
                    ),
                  ),
                  PlainAction(
                    context.tr('Add task', '添加任务'),
                    onTap: () => editTask(context, deck),
                  ),
                ] else
                  ActionButton(
                    context.tr('Add task', '添加任务'),
                    onTap: () => editTask(context, deck),
                  ),
              ],
            ),
          ),
        ] else ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr(
                    '${done.length}/${tasks.length} done · $duration',
                    '已完成 ${done.length}/${tasks.length} · $duration',
                  ),
                  style: context.captionStyle,
                ),
              ),
              PlainAction(
                context.tr('Add task', '添加任务'),
                icon: Icons.add_rounded,
                onTap: () => editTask(context, deck),
              ),
            ],
          ),
          LinearProgressIndicator(
            value: done.length / tasks.length,
            minHeight: 4,
            color: context.accent,
            backgroundColor: context.track,
            borderRadius: BorderRadius.circular(4),
          ),
          const SizedBox(height: 12),
          if (excess > 0) ...[
            Semantics(
              liveRegion: true,
              child: Text(
                context.tr(
                  '${context.minutesLabel(excess)} over budget',
                  '超出每日预算 ${context.minutesLabel(excess)}',
                ),
                style: context.sectionStyle,
              ),
            ),
            if (tasks.any(deck.canTrim))
              PlainAction(
                context.tr('Rebalance auto tasks', '调整自动任务时长'),
                onTap: deck.rebalance,
              )
            else
              Text(
                context.tr(
                  'Only manual or completed tasks remain. Edit a task or increase your daily time.',
                  '只剩手动添加或已完成的任务。可编辑任务或增加每日可用时间。',
                ),
                style: context.captionStyle,
              ),
            const SizedBox(height: 12),
          ],
          if (next == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                context.tr('All done for today', '今日任务已全部完成'),
                style: context.sectionStyle,
              ),
            ),
          if (rows.isNotEmpty)
            Panel(
              child: Column(
                children: [
                  for (final (index, task) in rows.indexed) ...[
                    if (index > 0) const Rule(indent: 16),
                    _TaskRow(deck, task, task == next, toggle),
                  ],
                ],
              ),
            ),
          if (guiding) ...[const SizedBox(height: 24), _Countdown(deck)],
        ],
        const SizedBox(height: 12),
        if (!noCourses)
          PlainAction(
            context.tr('Manage chapters', '管理章节'),
            icon: Icons.menu_book_outlined,
            onTap: () => openChapters(context, deck),
          ),
      ],
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown(this.deck);

  final Deck deck;

  @override
  Widget build(BuildContext context) {
    final exam = deck.exam;
    final days = daysBetween(deck.today, exam.date);
    return Press(
      label: context.tr('Edit exam', '前往考试设置'),
      onTap: () => openSettings(context, deck),
      scale: 0.99,
      child: Panel(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    days > 0
                        ? context.tr('Until ${exam.name}', '距离${exam.name}')
                        : exam.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.captionStyle,
                  ),
                  const SizedBox(height: 6),
                  if (days > 0)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '$days',
                            style: context.type(
                              54,
                              color: context.accent,
                              weight: FontWeight.w700,
                              spacing: -2,
                              height: 1.04,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            context.tr(days == 1 ? 'day' : 'days', '天'),
                            style: context.type(17, color: context.muted),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    Text(
                      days == 0
                          ? context.tr('Exam day', '考试日')
                          : context.tr('Exam ended', '已结束'),
                      style: context.titleStyle,
                    ),
                    if (days < 0)
                      Text(
                        context.tr('Set next exam ›', '设置下一场考试 ›'),
                        style: context.linkStyle,
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            _DeskCalendar(exam.date),
          ],
        ),
      ),
    );
  }
}

// The small desk calendar always shows the actual target date.
class _DeskCalendar extends StatelessWidget {
  const _DeskCalendar(this.date);

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${context.longDate(date)} ${context.weekDay(date)}',
      excludeSemantics: true,
      child: Container(
        width: 88,
        height: 88,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: context.paper,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 28,
              alignment: Alignment.center,
              color: context.tint,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${date.year} · ${two(date.month)}',
                  style: context.labelStyle.copyWith(
                    color: context.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${date.day}',
                      style: context.type(
                        30,
                        weight: FontWeight.w700,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      context.weekDay(date),
                      style: context.labelStyle.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow(this.deck, this.task, this.next, this.onToggle);
  final Deck deck;
  final StudyTask task;
  final bool next;
  final ValueChanged<StudyTask> onToggle;

  @override
  Widget build(BuildContext context) {
    final done = deck.isDone(task);
    final recent = !done && deck.recentTaskId == task.id;
    final featured = next || recent;
    final details = [
      if (task.subject.isNotEmpty) task.subject,
      context.minutesLabel(task.minutes),
    ].join(' · ');
    void start() => deck.start(task: task);
    void edit() => editTask(context, deck, task);
    void toggle() => onToggle(task);
    final row = Row(
      children: [
        if (!featured)
          IconButton(
            tooltip: done
                ? context.tr('Undo', '取消完成')
                : context.tr('Mark done', '标为完成'),
            onPressed: toggle,
            icon: Icon(
              done ? Icons.check_circle_rounded : Icons.circle_outlined,
              color: done ? context.accent : context.quiet,
            ),
          ),
        Expanded(
          child: Press(
            onTap: done ? edit : start,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (featured)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: context.tint,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      recent
                          ? context.tr('Just focused', '刚刚专注')
                          : context.tr('Up next', '下一个任务'),
                      style: context.labelStyle.copyWith(
                        color: context.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                Text(
                  task.topic,
                  style: featured
                      ? context.sectionStyle
                      : context.type(
                          16,
                          weight: FontWeight.w600,
                          color: done ? context.muted : context.ink,
                        ),
                ),
                const SizedBox(height: 3),
                Text(details, style: context.captionStyle),
                if (task.carriedOver)
                  Text(
                    context.tr('Carried over', '昨天留下'),
                    style: context.linkStyle,
                  ),
              ],
            ),
          ),
        ),
        if (!featured && !done)
          IconButton(
            onPressed: start,
            tooltip: context.tr('Start focus', '开始专注'),
            icon: Icon(
              Icons.play_circle_outline_rounded,
              color: context.accent,
            ),
          ),
        IconButton(
          tooltip: context.tr('Edit task', '编辑任务'),
          icon: Icon(Icons.edit_outlined, size: 20, color: context.accent),
          onPressed: edit,
        ),
      ],
    );
    if (!featured) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: row,
      );
    }
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          row,
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ActionButton(
                  recent
                      ? context.tr('Mark done', '标为完成')
                      : context.tr('Start focus', '开始专注'),
                  compact: true,
                  icon: recent ? Icons.check_rounded : Icons.play_arrow_rounded,
                  onTap: recent ? toggle : start,
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: PlainAction(
                  recent
                      ? context.tr('Focus again', '再专注一次')
                      : context.tr('Mark done', '标为完成'),
                  onTap: recent ? start : toggle,
                  icon: recent
                      ? Icons.replay_rounded
                      : Icons.check_circle_outline_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
