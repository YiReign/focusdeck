import 'package:flutter/material.dart';

import '../deck.dart';
import '../study.dart';
import 'design.dart';
import 'settings.dart';

class TodayPage extends StatelessWidget {
  const TodayPage(this.deck, {super.key});

  final Deck deck;

  @override
  Widget build(BuildContext context) {
    final tasks = deck.tasks;
    final done = tasks.where(deck.isDone).toList();
    final todo = tasks.where((t) => !deck.isDone(t)).toList();
    final due = deck.dueNotes.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Heading(
          '今日',
          large: true,
          trailing: due == 0
              ? null
              : Press(
                  onTap: deck.openReviews,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(13, 11, 9, 11),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.74),
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: Colors.white),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.history_rounded, size: 18, color: pine),
                        const SizedBox(width: 5),
                        Text('$due 道待回看', style: linkStyle),
                        const Icon(Icons.chevron_right_rounded, size: 18, color: pine),
                      ],
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 22),
        _Countdown(deck),
        const SizedBox(height: 32),
        Heading(
          '今日计划',
          trailing: Text(
            tasks.isEmpty ? '尚未安排' : '已完成 ${done.length}/${tasks.length}  ·  ${deck.exam.minutes} 分钟',
            style: captionStyle,
          ),
        ),
        const SizedBox(height: 12),
        if (tasks.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
              tween: Tween<double>(begin: 0, end: done.length / tasks.length),
              builder: (context, value, _) => LinearProgressIndicator(
                value: value, minHeight: 5, color: pine, backgroundColor: line,
              ),
            ),
          ),
          const SizedBox(height: 17),
        ],
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 240),
          child: todo.isNotEmpty
              ? _NextTask(deck, todo.first, key: ValueKey(todo.first.id))
              : _PlanEmpty(deck, complete: done.isNotEmpty),
        ),
        if (todo.length > 1) ...[
          const SizedBox(height: 12),
          for (final task in todo.skip(1)) _TaskRow(deck, task, done: false),
        ],
        if (done.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('已完成  ${done.length}', style: captionStyle),
          const SizedBox(height: 4),
          for (final task in done) _TaskRow(deck, task, done: true),
        ],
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
      label: '前往考试设置',
      onTap: () => openSettings(context, deck),
      scale: 0.99,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  days > 0 ? '距离${exam.name}' : exam.name,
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
                        Text('$days', style: type(90, weight: FontWeight.w700, spacing: -4, height: 1.04)),
                        const SizedBox(width: 10),
                        Text('天', style: type(24, weight: FontWeight.w600)),
                      ],
                    ),
                  )
                else ...[
                  Text(days == 0 ? '考试日' : '已结束', style: titleStyle),
                  if (days < 0) Text('设置下一场考试 ›', style: linkStyle),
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
      label: '${longDate(date)} ${weekDay(date)}',
      excludeSemantics: true,
      child: SizedBox(
        width: 110, height: 120,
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
                    BoxShadow(color: Color(0x24132F2A), offset: Offset(0, 8), blurRadius: 14),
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
                            borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
                          ),
                          alignment: Alignment.center,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${date.year} · ${two(date.month)}',
                              style: type(13, weight: FontWeight.w700, color: Colors.white, spacing: 1),
                            ),
                          ),
                        ),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('${date.day}', style: type(44, weight: FontWeight.w700, spacing: -1.5, height: 1.1)),
                                Text(weekDay(date), style: type(12, color: muted, weight: FontWeight.w600)),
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
                          width: 6, height: 13,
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

class _NextTask extends StatelessWidget {
  const _NextTask(this.deck, this.task, {super.key});

  final Deck deck;
  final StudyTask task;

  @override
  Widget build(BuildContext context) {
    void begin() => deck.start(task: task);
    return Glass(
      accent: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(21, 18, 17, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Press(
              onTap: begin,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('下一个任务', style: linkStyle),
                      const Spacer(),
                      const Icon(Icons.schedule_rounded, color: muted, size: 16),
                      const SizedBox(width: 5),
                      Text('${task.minutes} 分钟', style: type(14, color: muted, weight: FontWeight.w600)),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Text(task.subject, style: type(26, weight: FontWeight.w700, spacing: -0.6)),
                  const SizedBox(height: 3),
                  Text(task.topic, style: type(16, color: muted)),
                ],
              ),
            ),
            const SizedBox(height: 19),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: ActionButton(
                    '开始专注', icon: Icons.play_arrow_rounded, onTap: begin, compact: true,
                  ),
                ),
                const SizedBox(width: 10),
                PlainAction(
                  '标为完成',
                  icon: Icons.check_circle_outline_rounded,
                  onTap: () => deck.toggle(task),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow(this.deck, this.task, {required this.done});

  final Deck deck;
  final StudyTask task;
  final bool done;

  @override
  Widget build(BuildContext context) {
    void toggle() => deck.toggle(task);
    return Column(
      children: [
        Row(
          children: [
            Press(
              onTap: toggle,
              label: done ? '取消完成${task.subject}' : '完成${task.subject}',
              child: SizedBox(
                width: 44,
                height: 56,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Icon(
                    done ? Icons.check_circle_rounded : Icons.circle_outlined,
                    size: 25, color: done ? pine : quiet,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Press(
                onTap: done ? toggle : () => deck.start(task: task),
                scale: 0.985,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(task.subject, style: type(17, weight: FontWeight.w600, color: done ? muted : ink)),
                            const SizedBox(height: 3),
                            Text(task.topic, style: captionStyle),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text('${task.minutes} 分钟', style: type(14, color: muted)),
                      if (!done) ...[
                        const SizedBox(width: 8),
                        const Icon(Icons.play_circle_outline_rounded, size: 23, color: pine),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const Rule(indent: 44),
      ],
    );
  }
}

class _PlanEmpty extends StatelessWidget {
  const _PlanEmpty(this.deck, {required this.complete});

  final Deck deck;
  final bool complete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        children: [
          Icon(complete ? Icons.check_circle_outline_rounded : Icons.menu_book_rounded, size: 40, color: pine),
          const SizedBox(height: 10),
          Text(complete ? '今日任务已全部完成' : '添加科目后生成计划', style: sectionStyle),
          PlainAction(
            complete ? '自由专注' : '前往设置',
            onTap: complete ? () => deck.go(1) : () => openSettings(context, deck),
          ),
        ],
      ),
    );
  }
}
