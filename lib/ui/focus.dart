import 'dart:math' as math;

import 'package:flutter/scheduler.dart' show Ticker;
import 'package:material_ui/material_ui.dart';

import '../deck.dart';
import '../glass/motion.dart';
import '../session.dart';
import '../study.dart';
import 'design.dart';

Future<String?> _pickSubject(BuildContext context, Deck deck, String selected) {
  return showPanel<String>(
    context,
    context.tr('Choose a subject', '选择科目'),
    Builder(
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final name in [
            '',
            ...deck.exam.subjects.map((s) => s.name),
          ]) ...[
            Press(
              onTap: () => Navigator.pop(sheetContext, name),
              selected: selected == name,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        name.isEmpty ? context.tr('No subject', '不选科目') : name,
                        style: sheetContext.bodyStyle,
                      ),
                    ),
                    if (selected == name)
                      Icon(Icons.check_rounded, color: sheetContext.accent),
                  ],
                ),
              ),
            ),
            const Rule(),
          ],
        ],
      ),
    ),
  );
}

class FocusPage extends StatelessWidget {
  const FocusPage(this.deck, {super.key});

  final Deck deck;

  @override
  Widget build(BuildContext context) {
    final duration = deck.preset * Duration.millisecondsPerMinute;
    final focus = deck.dailyMs[dayKey(deck.today)] ?? 0;
    final available =
        MediaQuery.sizeOf(context).height -
        contentInsets(context, flow: false).vertical;
    final compact = available < 500;
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: pageTitleInsets,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              Semantics(
                header: true,
                child: Text(
                  context.tr('Focus', '专注'),
                  style: context.titleStyle,
                ),
              ),
              Text(
                context.tr(
                  '${context.focusLabel(focus)} today',
                  '今日已专注 ${context.focusLabel(focus)}',
                ),
                style: context.captionStyle,
              ),
            ],
          ),
        ),
        SizedBox(height: compact ? 10 : 16),
        _Presets(deck),
        SizedBox(height: compact ? 14 : 22),
        _Dial(
          diameter: (available - (compact ? 226 : 252))
              .clamp(182.0, 344.0)
              .toDouble(),
          totalMs: duration,
          label: context.tr('Tap a time to start', '点选时长直接开始'),
        ),
        SizedBox(height: compact ? 3 : 10),
        Center(
          child: PlainAction(
            deck.freeSubject.isEmpty
                ? context.tr('Subject (optional)', '选择科目（可选）')
                : deck.freeSubject,
            icon: Icons.expand_more_rounded,
            onTap: () async {
              final name = await _pickSubject(context, deck, deck.freeSubject);
              if (context.mounted && name != null) deck.chooseSubject(name);
            },
          ),
        ),
        SizedBox(height: compact ? 6 : 10),
        ActionButton(
          context.tr('Start focus', '开始专注'),
          icon: Icons.play_arrow_rounded,
          onTap: () => deck.start(),
        ),
      ],
    );
  }
}

class _Presets extends StatelessWidget {
  const _Presets(this.deck);

  final Deck deck;
  static const options = [15, 25, 45];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      height: 52,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(panelRadius),
        color: context.card,
        border: Border.fromBorderSide(context.panelBorder),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          SelectionPill(
            index: options.indexOf(deck.preset),
            count: options.length,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: context.tint,
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final option in options)
                Expanded(
                  child: Press(
                    selected: deck.preset == option,
                    onTap: () => deck.start(minutes: option),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          context.minutesLabel(option),
                          style: context.type(
                            15,
                            weight: FontWeight.w600,
                            color: deck.preset == option
                                ? context.accent
                                : context.muted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class TimerPage extends StatelessWidget {
  const TimerPage(this.deck, this.run, {super.key});

  final Deck deck;
  final Session run;

  @override
  Widget build(BuildContext context) {
    final rest = run.stage == Stage.rest;
    final paused = run.sinceMs == null;
    final breakDuration = context.minutesLabel(5);
    final subject = run.subject.isEmpty
        ? context.tr('Free focus', '自由专注')
        : run.subject;
    final size = MediaQuery.sizeOf(context);
    final compact =
        size.width < 360 || MediaQuery.textScalerOf(context).scale(17) > 20;
    final timer = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: pageTitleInsets,
              child: Heading(
                rest ? context.tr('Take a break', '休息一下') : subject,
                large: true,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              rest
                  ? context.tr(
                      '${context.focusLabel(run.workedMs)} focused · $breakDuration break',
                      '已专注 ${context.focusLabel(run.workedMs)}，休息 $breakDuration',
                    )
                  : run.topic.isEmpty
                  ? context.tr(
                      '${context.minutesLabel(run.minutes)} session',
                      '本轮 ${context.minutesLabel(run.minutes)}',
                    )
                  : run.topic,
              style: context.type(16, color: context.muted),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final stage in Stage.values)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    height: 4,
                    width: stage == run.stage ? 26 : 16,
                    margin: const EdgeInsets.only(right: 4),
                    decoration: BoxDecoration(
                      color: stage.index <= run.stage.index
                          ? context.accent
                          : context.line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                const SizedBox(width: 4),
                Text(
                  '${run.stage.index + 1} / ${Stage.values.length}',
                  style: context.captionStyle,
                ),
              ],
            ),
          ],
        ),
        // Reserve a minimum dial size for scrolling. Expanded gives the
        // dial any space left after measuring the text and controls.
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(
              vertical: size.height < 680 ? 12 : 36,
            ),
            child: SizedBox(
              height: 156,
              child: _Dial(
                remainingMs: () => run.remaining(deck.now()),
                totalMs: run.durationMs,
                ticking: !paused,
                label: rest
                    ? context.tr('On break', '休息中')
                    : paused
                    ? context.tr('Paused', '已暂停')
                    : context.tr('Focusing', '专注中'),
              ),
            ),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              rest
                  ? (run.taskId == null
                        ? context.tr(
                            'Back to Today after the break',
                            '休息后返回今日计划',
                          )
                        : context.tr(
                            'Check off the task on Today when you finish it.',
                            '休息后回到今日计划，完成了就打勾',
                          ))
                  : context.tr(
                      'A $breakDuration break follows this session',
                      '专注结束后休息 $breakDuration',
                    ),
              style: context.captionStyle,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            if (rest)
              ActionButton(
                context.tr('Skip break and return to Today', '跳过休息，返回今日'),
                onTap: deck.leave,
              )
            else
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: ActionButton(
                      context.tr('End', '结束'),
                      compact: compact,
                      icon: Icons.stop_rounded,
                      secondary: true,
                      onTap: deck.finishFocus,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: ActionButton(
                      paused
                          ? context.tr('Resume', '继续')
                          : context.tr('Pause', '暂停'),
                      compact: compact,
                      icon: paused
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                      onTap: deck.togglePause,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
    return IntrinsicHeight(child: timer);
  }
}

class _Dial extends StatefulWidget {
  const _Dial({
    this.remainingMs,
    required this.totalMs,
    this.ticking = false,
    required this.label,
    this.diameter,
  });

  final int Function()? remainingMs;
  final int totalMs;
  final bool ticking;
  final String label;
  final double? diameter;

  @override
  State<_Dial> createState() => _DialState();
}

class _DialState extends State<_Dial> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _fraction = ValueNotifier<double>(1);
  final _seconds = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) => _sample());
    _sync();
  }

  @override
  void didUpdateWidget(_Dial oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    _ticker.stop();
    _sample();
    if (widget.ticking && _seconds.value > 0) _ticker.start();
  }

  // Frames only request a repaint. Animation speed and accessibility settings
  // must never change the wall-clock deadline shared with the session.
  void _sample() {
    final ms = widget.remainingMs?.call() ?? widget.totalMs;
    _fraction.value = ms / widget.totalMs;
    _seconds.value = (ms + 999) ~/ 1000;
    if (ms == 0) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _fraction.dispose();
    _seconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    final diameter =
        widget.diameter ?? (height * 0.39).clamp(220.0, 344.0).toDouble();
    return Center(
      child: SizedBox(
        width: diameter,
        child: AspectRatio(
          aspectRatio: 1,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _RingPainter(
                _fraction,
                context.accent,
                context.card,
                context.track,
              ),
              child: Center(
                child: FractionallySizedBox(
                  widthFactor: 0.64,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ValueListenableBuilder<int>(
                          valueListenable: _seconds,
                          builder: (context, value, _) => Text(
                            clockDigits(value * 1000),
                            style: context.type(
                              64,
                              weight: FontWeight.w600,
                              spacing: -2.5,
                              height: 1.12,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          widget.label,
                          style: context.type(
                            15,
                            color: context.accent,
                            weight: FontWeight.w600,
                            spacing: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.fraction, this.accent, this.face, this.track)
    : super(repaint: fraction);

  final ValueNotifier<double> fraction;
  final Color accent, face, track;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 9;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawCircle(center, radius, Paint()..color = face);
    canvas.drawCircle(center, radius, ring);
    const start = -math.pi / 2;
    final sweep = 2 * math.pi * fraction.value;
    ring.color = accent;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      start,
      sweep,
      false,
      ring,
    );
    final tip = center + Offset.fromDirection(start + sweep, radius);
    canvas.drawCircle(tip, 9, Paint()..color = face);
    canvas.drawCircle(tip, 6, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.accent != accent ||
      oldDelegate.face != face ||
      oldDelegate.track != track;
}
