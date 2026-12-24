import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../deck.dart';
import '../glass/motion.dart';
import '../glass/overlay.dart';
import '../glass/surface.dart';
import '../session.dart';
import 'design.dart';
import 'focus.dart';
import 'progress.dart';
import 'settings.dart';
import 'today.dart';

class Shell extends StatefulWidget {
  const Shell(this.deck, {super.key});

  final Deck deck;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  Deck get deck => widget.deck;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) deck.refresh(catchingUp: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _exit() async {
    final run = deck.session;
    if (run == null) return;
    if (run.stage == Stage.focus) {
      final leave = await confirm(
        context,
        context.tr('Leave this session?', '退出本次专注？'),
        context.tr(
          'Your focus time will count. The task stays on your plan.',
          '已用时间会计入进度，未完成的任务仍会保留。',
        ),
        context.tr('Exit', '退出'),
      );
      if (!mounted || !leave || !identical(deck.session, run)) return;
    }
    deck.leave();
  }

  Widget _page(Session? run) {
    if (run != null) return TimerPage(deck, run);
    return switch (deck.tab) {
      1 => FocusPage(deck),
      2 => ProgressPage(deck),
      _ => TodayPage(deck),
    };
  }

  Widget _content(Session? run) {
    final page = _page(run);
    final insets = contentInsets(context, flow: run != null);
    return Center(
      key: ValueKey<Object>(run?.stage ?? deck.tab),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: LayoutBuilder(
          builder: (context, bounds) => SingleChildScrollView(
            padding: insets,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: math.max(0.0, bounds.maxHeight - insets.vertical),
              ),
              child: page,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: deck,
      builder: (context, _) {
        final run = deck.session;
        return PopScope<Object?>(
          canPop: run == null,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) _exit();
          },
          child: Scaffold(
            body: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFE6F1EC), paper, Color(0xFFEDF2F0)],
                  stops: [0, 0.49, 1],
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(
                    painter: _Backdrop(MediaQuery.paddingOf(context)),
                  ),
                  RepaintBoundary(child: _content(run)),
                  Positioned(
                    top: MediaQuery.paddingOf(context).top + 6,
                    left: 12,
                    right: 12,
                    child: _TopBar(deck, onExit: _exit),
                  ),
                  if (run == null)
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 12 + MediaQuery.paddingOf(context).bottom,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 490),
                          child: _Tabs(deck),
                        ),
                      ),
                    ),
                  if (deck.saveFailed)
                    Positioned(
                      top: MediaQuery.paddingOf(context).top + barHeight,
                      left: 0,
                      right: 0,
                      child: ColoredBox(
                        color: tint,
                        child: PlainAction(
                          context.tr('Save failed. Tap to retry', '保存失败，点此重试'),
                          onTap: deck.retrySave,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// Soft pools of color behind the bars give the lens detail to bend even at
// rest. Paint them below the scrolling content so text passes over them.
class _Backdrop extends CustomPainter {
  const _Backdrop(this.insets);
  final EdgeInsets insets;

  @override
  void paint(Canvas canvas, Size size) {
    void glow(Offset center, double radius, Color color) {
      final bounds = Rect.fromCircle(center: center, radius: radius);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
              .createShader(bounds),
      );
    }

    final cx = size.width / 2;
    final dx = math.min(cx, 250.0);
    final bottom = size.height - insets.bottom;
    glow(Offset(cx + dx * .52, insets.top), 128, const Color(0x984fc5b5));
    glow(Offset(cx - dx * .35, bottom), 138, const Color(0xb04cc6ad));
    glow(Offset(cx + dx * .80, bottom - 30), 108, const Color(0x88739ecd));
  }

  @override
  bool shouldRepaint(_Backdrop oldDelegate) => oldDelegate.insets != insets;
}

class _TopBar extends StatelessWidget {
  const _TopBar(this.deck, {required this.onExit});

  final Deck deck;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final dark = darkGlass(context);
    final foreground = dark ? Colors.white : ink;
    final action = dark ? const Color(0xffc2fcef) : pine;
    final run = deck.session;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580),
        child: LiquidGlassSurface(
          role: GlassRole.top,
          radius: barHeight / 2,
          child: Container(
            height: barHeight,
            padding: const EdgeInsets.only(left: 16, right: 5),
            child: run == null
                ? Row(
                    children: [
                      _Mark(action),
                      const SizedBox(width: 9),
                      Expanded(
                        flex: 3,
                        child: FittedBox(
                          alignment: Alignment.centerLeft,
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'FocusDeck',
                            style: type(
                              18,
                              color: foreground,
                              weight: FontWeight.w700,
                              spacing: -0.7,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FittedBox(
                          alignment: Alignment.centerRight,
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${context.shortDate(deck.today)}  ${context.weekDay(deck.today)}',
                            style: type(
                              14,
                              color: foreground,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      IconButton(
                        tooltip: context.tr('More', '更多'),
                        icon: Icon(Icons.more_horiz_rounded, color: foreground),
                        onPressed: () async {
                          final settings = await Navigator.push<bool>(
                            context,
                            GlassOverlay<bool>(
                              context,
                              LiquidGlassSurface(
                                role: GlassRole.menu,
                                radius: 22,
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: PlainAction(
                                    context.tr('Settings', '设置'),
                                    icon: Icons.settings_outlined,
                                    color: action,
                                    onTap: () => Navigator.pop(context, true),
                                  ),
                                ),
                              ),
                              menu: true,
                            ),
                          );
                          if (settings == true && context.mounted) {
                            openSettings(context, deck);
                          }
                        },
                      ),
                    ],
                  )
                : Row(
                    children: [
                      PlainAction(
                        run.stage == Stage.rest
                            ? context.tr('Back', '返回')
                            : context.tr('Exit', '退出'),
                        icon: Icons.close_rounded,
                        color: action,
                        onTap: onExit,
                      ),
                      const Spacer(),
                      for (final stage in Stage.values)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          height: 4,
                          width: stage == run.stage ? 26 : 16,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: stage.index <= run.stage.index
                                ? action
                                : (dark ? Colors.white24 : line),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      const Spacer(),
                      SizedBox(
                        width: 52,
                        child: Text(
                          '${run.stage.index + 1} / ${Stage.values.length}',
                          style: captionStyle.copyWith(color: foreground),
                          textAlign: TextAlign.right,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: 0.22,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Container(
              width: 5,
              height: 20.0 - 3.0 * i,
              margin: const EdgeInsets.symmetric(horizontal: 1),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 1.0 - i * 0.24),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
        ],
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs(this.deck);

  final Deck deck;
  List<(IconData, String)> items(BuildContext context) => [
    (Icons.today_outlined, context.tr('Today', '今日')),
    (Icons.timer_outlined, context.tr('Focus', '专注')),
    (Icons.bar_chart_rounded, context.tr('Progress', '进度')),
  ];

  @override
  Widget build(BuildContext context) {
    final tabs = items(context);
    final inactive = darkGlass(context) ? Colors.white : ink;
    return LiquidGlassSurface(
      role: GlassRole.tabs,
      radius: 32,
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: SizedBox(
          height: 54,
          child: Stack(
            fit: StackFit.expand,
            children: [
              SelectionPill(
                index: deck.tab,
                count: tabs.length,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: tint,
                    borderRadius: BorderRadius.circular(27),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    Expanded(
                      child: Semantics(
                        selected: i == deck.tab,
                        button: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => deck.go(i),
                          child: TweenAnimationBuilder<Color?>(
                            tween: ColorTween(
                              end: i == deck.tab ? pine : inactive,
                            ),
                            duration: const Duration(milliseconds: 180),
                            builder: (_, color, _) => FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(tabs[i].$1, size: 24, color: color!),
                                  const SizedBox(height: 3),
                                  Text(
                                    tabs[i].$2,
                                    style: type(
                                      11.5,
                                      color: color,
                                      weight: i == deck.tab
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ],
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
        ),
      ),
    );
  }
}
