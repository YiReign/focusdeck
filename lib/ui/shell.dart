import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../deck.dart';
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
    if (state == AppLifecycleState.resumed) deck.refresh();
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
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    reverseDuration: const Duration(milliseconds: 180),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.025),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: _content(run),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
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

class _TopBar extends StatelessWidget {
  const _TopBar(this.deck, {required this.onExit});

  final Deck deck;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final run = deck.session;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: Color(0xBFF3F7F4),
            border: Border(bottom: BorderSide(color: Color(0xCCFFFFFF))),
          ),
          child: SafeArea(
            bottom: false,
            child: Center(
              child: Container(
                height: barHeight,
                constraints: const BoxConstraints(maxWidth: 600),
                padding: const EdgeInsets.symmetric(horizontal: gutter),
                child: run == null
                    ? Row(
                        children: [
                          const _Mark(),
                          const SizedBox(width: 9),
                          Text(
                            'FocusDeck',
                            style: type(
                              18,
                              weight: FontWeight.w800,
                              spacing: -0.7,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FittedBox(
                              alignment: Alignment.centerRight,
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${context.shortDate(deck.today)}  ${context.weekDay(deck.today)}',
                                style: type(
                                  14,
                                  color: muted,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          PopupMenuButton<String>(
                            tooltip: context.tr('More', '更多'),
                            position: PopupMenuPosition.under,
                            color: paper,
                            surfaceTintColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                              side: const BorderSide(color: Colors.white),
                            ),
                            onSelected: (_) => openSettings(context, deck),
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'settings',
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.settings_outlined,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      context.tr('Settings', '设置'),
                                      style: bodyStyle,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            child: const SizedBox.square(
                              dimension: 44,
                              child: Glass(
                                radius: 22,
                                child: Icon(Icons.more_horiz_rounded),
                              ),
                            ),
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
                                    ? pine
                                    : line,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          const Spacer(),
                          SizedBox(
                            width: 52,
                            child: Text(
                              '${run.stage.index + 1} / ${Stage.values.length}',
                              style: captionStyle,
                              textAlign: TextAlign.right,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark();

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
                color: pine.withValues(alpha: 1.0 - i * 0.24),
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
    return Glass(
      radius: 42,
      floating: true,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: SizedBox(
          height: 58,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedAlign(
                alignment: Alignment(
                  -1.0 + 2 * deck.tab / (tabs.length - 1),
                  0,
                ),
                duration: const Duration(milliseconds: 340),
                curve: Curves.easeOutQuart,
                child: FractionallySizedBox(
                  widthFactor: 1 / tabs.length,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: tint.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(36),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.88),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    Expanded(
                      child: Press(
                        onTap: () => deck.go(i),
                        selected: i == deck.tab,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                tabs[i].$1,
                                size: 24,
                                color: i == deck.tab ? pine : muted,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                tabs[i].$2,
                                style: type(
                                  11.5,
                                  color: i == deck.tab ? pine : muted,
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
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
