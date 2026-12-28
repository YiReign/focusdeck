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

  Future<void> _more() async {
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
              color: darkGlass(context) ? const Color(0xffc2fcef) : pine,
              onTap: () => Navigator.pop(context, true),
            ),
          ),
        ),
        menu: true,
      ),
    );
    if (settings == true && mounted) openSettings(context, deck);
  }

  Widget _cornerButton(Session? run) {
    return LiquidGlassSurface(
      role: GlassRole.top,
      radius: cornerButtonSize / 2,
      child: SizedBox.square(
        dimension: cornerButtonSize,
        child: IconButton(
          tooltip: run == null
              ? context.tr('More', '更多')
              : context.tr('Exit', '退出'),
          icon: Icon(
            run == null ? Icons.more_horiz_rounded : Icons.close_rounded,
            color: darkGlass(context) ? Colors.white : ink,
          ),
          onPressed: run == null ? _more : _exit,
        ),
      ),
    );
  }

  Widget _content(Session? run) {
    final page = _page(run);
    final insets = contentInsets(context, flow: run != null);
    final padding = deck.saveFailed ? insets.copyWith(top: 8) : insets;
    final scroll = RepaintBoundary(
      key: ValueKey<Object>(run?.stage ?? deck.tab),
      child: LayoutBuilder(
        builder: (context, bounds) => SingleChildScrollView(
          padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(0.0, bounds.maxHeight - padding.vertical),
            ),
            child: page,
          ),
        ),
      ),
    );
    return SafeArea(
      top: false,
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (deck.saveFailed)
                    Padding(
                      padding: EdgeInsets.only(
                        top: insets.top,
                        left: gutter,
                        right: gutter + pageTitleInsets.right,
                      ),
                      child: ColoredBox(
                        color: tint,
                        child: PlainAction(
                          context.tr('Save failed. Tap to retry', '保存失败，点此重试'),
                          onTap: deck.retrySave,
                        ),
                      ),
                    ),
                  Expanded(child: scroll),
                ],
              ),
              Positioned(
                top: insets.top,
                right: gutter,
                child: _cornerButton(run),
              ),
            ],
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
                  _content(run),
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
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// Soft pools of color behind the controls give the lens detail to bend even at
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
