import 'package:flutter/material.dart';

import '../deck.dart';
import '../study.dart';
import 'design.dart';
import 'settings.dart';
import 'editors.dart';

class TodayPage extends StatelessWidget {
  const TodayPage(this.deck, {super.key});

  final Deck deck;

  @override
  Widget build(BuildContext context) {
    final tasks = deck.tasks;
    final done = tasks.where(deck.isDone).toList();
    final minutes = tasks.fold<int>(0, (sum, t) => sum + t.minutes);
    final next =
        tasks
            .where((t) => t.id == deck.recentTaskId && !deck.isDone(t))
            .firstOrNull ??
        tasks.where((t) => !deck.isDone(t)).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Heading(context.tr('Today’s plan', '今日计划'), large: true),
        const SizedBox(height: 16),
        _Countdown(deck),
        const SizedBox(height: 16),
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
          value: tasks.isEmpty ? 0 : done.length / tasks.length,
          minHeight: 4,
          color: pine,
          backgroundColor: line,
          borderRadius: BorderRadius.circular(4),
        ),
        const SizedBox(height: 12),
        if (next == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              tasks.isEmpty
                  ? context.tr(
                      'No tasks yet. Add a task or select more chapters.',
                      '暂无任务，请添加任务或选择更多章节。',
                    )
                  : context.tr('All done for today', '今日任务已全部完成'),
              style: sectionStyle,
            ),
          ),
        for (final task in tasks) _TaskRow(deck, task, task == next),
        const SizedBox(height: 12),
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
  const _TaskRow(this.deck, this.task, this.next);
  final Deck deck;
  final StudyTask task;
  final bool next;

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
    void toggle() => deck.toggle(task);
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
      child: Glass(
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
                      context.tr('Focus now', '开始专注'),
                      compact: true,
                      icon: Icons.play_arrow_rounded,
                      onTap: start,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: PlainAction(
                      context.tr('Mark done', '标为完成'),
                      onTap: toggle,
                      icon: Icons.check_circle_outline_rounded,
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
