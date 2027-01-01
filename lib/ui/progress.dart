import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../deck.dart';
import '../study.dart';
import 'design.dart';

class ProgressPage extends StatefulWidget {
  const ProgressPage(this.deck, {super.key});

  final Deck deck;

  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> {
  int _selected = 6;

  @override
  Widget build(BuildContext context) {
    final deck = widget.deck;
    final dates = List.generate(7, (i) => shiftDate(deck.today, i - 6));
    final values = [for (final d in dates) deck.dailyMs[dayKey(d)] ?? 0];
    final total = values.fold<int>(0, (sum, v) => sum + v);
    final peak = values.fold<int>(0, (a, b) => math.max(a, b));
    final step = math.max(10, (peak / (3 * 10 * 60000)).ceil() * 10);
    final selected = dates[_selected];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: pageTitleInsets,
          child: Heading(context.tr('Progress', '进度'), large: true),
        ),
        const SizedBox(height: 16),
        if (total == 0) ...[
          Text(
            context.tr(
              'Your daily focus time will appear here after a session.',
              '完成一次专注后，这里会显示每天的专注时长。',
            ),
            style: context.captionStyle,
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: PlainAction(
              context.tr('Choose a focus time', '选择专注时长'),
              icon: Icons.timer_outlined,
              onTap: () => deck.go(1),
            ),
          ),
        ],
        Panel(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [
                  Text(
                    context.tr('Last 7 days', '近 7 天专注'),
                    style: context.sectionStyle,
                  ),
                  Text(
                    '${context.shortDate(dates.first)} – ${context.shortDate(deck.today)}',
                    style: context.captionStyle,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '${total > 0 && total < 60000 ? (total / 1000).ceil() : total ~/ 60000}',
                      style: context.type(
                        44,
                        color: context.accent,
                        weight: FontWeight.w700,
                        spacing: -1.5,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      total > 0 && total < 60000
                          ? context.tr('sec', '秒')
                          : context.tr('min', '分钟'),
                      style: context.type(16, color: context.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, bounds) {
                  const axisWidth = 34.0;
                  final horizontal =
                      bounds.maxWidth < axisWidth + 44 * dates.length;
                  final bars = [
                    for (final (i, date) in dates.indexed)
                      _Bar(
                        horizontal: horizontal,
                        duration: context.focusLabel(values[i]),
                        ratio: values[i] / (step * 3 * 60000),
                        label: i == 6
                            ? context.tr('Today', '今')
                            : horizontal
                            ? context.weekDay(date)
                            : context.tr(
                                context.weekDay(date).substring(0, 1),
                                weekdays[date.weekday - 1],
                              ),
                        description: context.tr(
                          '${context.shortDate(date)}, ${context.focusLabel(values[i])} focused',
                          '${context.shortDate(date)}，专注 ${context.focusLabel(values[i])}',
                        ),
                        selected: _selected == i,
                        onTap: () => setState(() => _selected = i),
                      ),
                  ];
                  if (horizontal) {
                    return Column(children: bars);
                  }
                  return SizedBox(
                    height: 192,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          bottom: 24,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              for (var i = 3; i >= 0; i--)
                                Row(
                                  children: [
                                    SizedBox(
                                      width: axisWidth,
                                      child: Text(
                                        '${step * i}',
                                        style: context.labelStyle.copyWith(
                                          color: context.quiet,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    const Expanded(child: Rule()),
                                  ],
                                ),
                            ],
                          ),
                        ),
                        Positioned.fill(
                          top: 7,
                          left: axisWidth,
                          child: Row(
                            children: [
                              for (final bar in bars) Expanded(child: bar),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),
              const Rule(),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                children: [
                  Text(
                    '${context.shortDate(selected)}  ${context.weekDay(selected)}',
                    style: context.captionStyle,
                  ),
                  Text(
                    context.focusLabel(values[_selected]),
                    style: context.linkStyle,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Heading(context.tr('All time', '累计进度')),
        const SizedBox(height: 12),
        Panel(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Stat(context.tr('Minutes', '专注分钟'), deck.focusMs ~/ 60000),
                    VerticalDivider(
                      width: 20,
                      thickness: 0,
                      color: context.line,
                    ),
                    _Stat(context.tr('Tasks done', '完成任务'), deck.completed),
                    VerticalDivider(
                      width: 20,
                      thickness: 0,
                      color: context.line,
                    ),
                    _Stat(
                      context.tr('Streak', '连续打卡'),
                      deck.streak,
                      unit: context.tr('days', '天'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Rule(),
              const SizedBox(height: 12),
              Text(
                context.tr(
                  'Focus or finish a task each day to keep your streak. Pauses and breaks are excluded.',
                  '每天专注或完成一项任务即可打卡。专注时长按实际用时累计，暂停时间不计入。',
                ),
                style: context.captionStyle,
              ),
            ],
          ),
        ),
        if (deck.exam.subjects.isNotEmpty) ...[
          const SizedBox(height: 24),
          Heading(context.tr('Chapter coverage', '章节完成进度')),
          const SizedBox(height: 12),
          Panel(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                for (final subject in deck.exam.subjects) ...[
                  if (subject != deck.exam.subjects.first)
                    const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(subject.name, style: context.bodyStyle),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${subject.completedChapters}/${subject.chapters.length}',
                        style: context.linkStyle,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: subject.coverage,
                    minHeight: 4,
                    color: context.accent,
                    backgroundColor: context.track,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.horizontal,
    required this.duration,
    required this.ratio,
    required this.label,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final bool horizontal;
  final String duration;
  final double ratio;
  final String label;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final day = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: horizontal ? Alignment.centerLeft : Alignment.center,
      child: Text(
        label,
        style: context.type(
          13,
          weight: FontWeight.w600,
          color: selected ? context.accent : context.quiet,
        ),
      ),
    );
    Widget bar(double length) => TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 560),
      curve: Curves.easeOutCubic,
      tween: Tween<double>(begin: 0, end: ratio),
      builder: (context, value, _) {
        final extent = math.max(3.0, value * length);
        return Container(
          width: horizontal ? extent : null,
          height: horizontal ? 16 : extent,
          decoration: BoxDecoration(
            color: selected
                ? context.accent
                : (ratio == 0
                      ? context.track
                      : context.accent.withValues(alpha: .38)),
            borderRadius: BorderRadius.circular(7),
          ),
        );
      },
    );
    return Press(
      label: description,
      onTap: onTap,
      selected: selected,
      child: ExcludeSemantics(
        child: horizontal
            ? SizedBox(
                height: 44,
                child: Row(
                  children: [
                    SizedBox(width: 64, child: day),
                    const SizedBox(width: 8),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, bounds) => Align(
                          alignment: Alignment.centerLeft,
                          child: bar(bounds.maxWidth),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 68,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          duration,
                          style: selected
                              ? context.linkStyle
                              : context.captionStyle,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  FractionallySizedBox(widthFactor: 0.57, child: bar(154)),
                  const SizedBox(height: 10),
                  SizedBox(height: 21, child: day),
                ],
              ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, {this.unit});

  final String label;
  final int value;
  final String? unit;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: context.captionStyle),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text.rich(
              TextSpan(
                text: '$value',
                style: context.type(
                  30,
                  color: context.accent,
                  weight: FontWeight.w700,
                  spacing: -0.7,
                ),
                children: [
                  if (unit != null)
                    TextSpan(
                      text: ' $unit',
                      style: context.type(15, color: context.muted),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
