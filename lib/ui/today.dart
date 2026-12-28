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
    final minutes = tasks.plannedMinutes;
    final excess = tasks.overBudgetMinutes(deck.exam.minutes);
    final next =
        tasks
            .where((t) => t.id == deck.recentTaskId && !deck.isDone(t))
            .firstOrNull ??
        tasks.where((t) => !deck.isDone(t)).firstOrNull;
    final guiding = deck.guide && next != null;
    final recent = next != null && next.id == deck.recentTaskId;
    final noCourses = deck.exam.subjects.isEmpty;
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
          style: captionStyle,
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
            style: bodyStyle,
          ),
          const SizedBox(height: 6),
          _TaskRow(deck, next, true, toggle),
        ] else if (tasks.isNotEmpty) ...[
          _Countdown(deck),
          const SizedBox(height: 16),
        ],
        if (tasks.isEmpty) ...[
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
            style: bodyStyle,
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
        ] else ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr(
                    '${done.length}/${tasks.length} done · $minutes min',
                    '已完成 ${done.length}/${tasks.length} · $minutes 分钟',
                  ),
                  style: captionStyle,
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
            color: pine,
            backgroundColor: line,
            borderRadius: BorderRadius.circular(4),
          ),
          const SizedBox(height: 12),
          if (excess > 0) ...[
            Semantics(
              liveRegion: true,
              child: Text(
                context.tr('$excess min over budget', '超出每日预算 $excess 分钟'),
                style: sectionStyle,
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
                style: captionStyle,
              ),
            const SizedBox(height: 12),
          ],
          if (next == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                context.tr('All done for today', '今日任务已全部完成'),
                style: sectionStyle,
              ),
            ),
          for (final task in tasks)
            if (!guiding || task != next)
              _TaskRow(deck, task, task == next, toggle),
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
                  style: type(18, weight: FontWeight.w600, color: muted),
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
                          style: type(
                            68,
                            weight: FontWeight.w700,
                            spacing: -4,
                            height: 1.04,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          context.tr(days == 1 ? 'day' : 'days', '天'),
                          style: type(24, weight: FontWeight.w600),
                        ),
                      ],
                    ),
                  )
                else ...[
                  Text(
                    days == 0
                        ? context.tr('Exam day', '考试日')
                        : context.tr('Exam ended', '已结束'),
                    style: titleStyle,
                  ),
                  if (days < 0)
                    Text(
                      context.tr('Set next exam ›', '设置下一场考试 ›'),
                      style: linkStyle,
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: _DeskCalendar(exam.date),
          ),
        ],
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
    final radius = BorderRadius.circular(20);
    return Semantics(
      label: '${context.longDate(date)} ${context.weekDay(date)}',
      excludeSemantics: true,
      child: SizedBox(
        width: 100,
        height: 106,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              top: 6,
              child: Transform.rotate(
                angle: -0.10,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFFAFD8CD),
                    border: Border.all(color: Colors.white),
                    borderRadius: radius,
                  ),
                ),
              ),
            ),
            Transform.rotate(
              angle: 0.075,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: radius,
                  border: Border.all(color: Colors.white, width: 1.5),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x24132F2A),
                      offset: Offset(0, 8),
                      blurRadius: 14,
                    ),
                  ],
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          height: 35,
                          decoration: const BoxDecoration(
                            color: pine,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(18),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${date.year} · ${two(date.month)}',
                              style: type(
                                13,
                                weight: FontWeight.w700,
                                color: Colors.white,
                                spacing: 1,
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
                                  style: type(
                                    36,
                                    weight: FontWeight.w700,
                                    spacing: -1.5,
                                    height: 1.1,
                                  ),
                                ),
                                Text(
                                  context.weekDay(date),
                                  style: type(
                                    12,
                                    color: muted,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    for (final x in [23.0, 78.0])
                      Positioned(
                        left: x,
                        top: -6,
                        child: Container(
                          width: 6,
                          height: 13,
                          decoration: BoxDecoration(
                            color: const Color(0xFFC7DFD9),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Colors.white),
                          ),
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
      context.tr('${task.minutes} min', '${task.minutes} 分钟'),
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
              color: done ? pine : quiet,
            ),
          ),
        Expanded(
          child: Press(
            onTap: done ? edit : start,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (featured)
                  Text(
                    recent
                        ? context.tr('Just focused', '刚刚专注')
                        : context.tr('Up next', '下一个任务'),
                    style: linkStyle,
                  ),
                Text(
                  task.topic,
                  style: type(
                    featured ? 21 : 16,
                    weight: FontWeight.w700,
                    color: done ? muted : ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(details, style: captionStyle),
                if (task.carriedOver)
                  Text(context.tr('Carried over', '昨天留下'), style: linkStyle),
              ],
            ),
          ),
        ),
        if (!featured && !done)
          IconButton(
            onPressed: start,
            tooltip: context.tr('Start focus', '开始专注'),
            icon: const Icon(Icons.play_circle_outline_rounded, color: pine),
          ),
        IconButton(
          tooltip: context.tr('Edit task', '编辑任务'),
          icon: const Icon(Icons.edit_outlined, size: 20, color: muted),
          onPressed: edit,
        ),
      ],
    );
    if (!featured) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: row,
          ),
          const Rule(),
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Panel(
        accent: true,
        child: Padding(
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
                      icon: recent
                          ? Icons.check_rounded
                          : Icons.play_arrow_rounded,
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
        ),
      ),
    );
  }
}
