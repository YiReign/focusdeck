import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../widgets/glass_card.dart';

class FocusPage extends StatefulWidget {
  const FocusPage({required this.appState, super.key});

  final AppState appState;

  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> {
  static const int _focusSeconds = 25 * 60;
  static const int _breakSeconds = 5 * 60;

  Timer? _timer;
  int _remainingSeconds = _focusSeconds;
  bool _isRunning = false;
  bool _isFocusMode = true;
  String? _selectedTaskId;

  int get _totalSeconds => _isFocusMode ? _focusSeconds : _breakSeconds;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _toggleTimer() {
    if (_isRunning) {
      _timer?.cancel();
      setState(() => _isRunning = false);
      return;
    }
    setState(() => _isRunning = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds > 1) {
        setState(() => _remainingSeconds--);
      } else {
        timer.cancel();
        if (_isFocusMode) {
          widget.appState.addFocusMinutes(25);
        }
        setState(() {
          _isFocusMode = !_isFocusMode;
          _remainingSeconds = _isFocusMode ? _focusSeconds : _breakSeconds;
          _isRunning = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isFocusMode
                  ? '休息结束，已切换到专注计时。'
                  : '本轮完成，已记录 25 分钟专注。',
            ),
          ),
        );
      }
    });
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      _remainingSeconds = _totalSeconds;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        final tasks = widget.appState.tasks;
        final validSelection = tasks.any((task) => task.id == _selectedTaskId);
        final progress = 1 - (_remainingSeconds / _totalSeconds);
        final minutes = _remainingSeconds ~/ 60;
        final seconds = _remainingSeconds % 60;

        return SafeArea(
          bottom: false,
          child: Stack(
            children: <Widget>[
              ListView(
                padding: const EdgeInsets.fromLTRB(18, 118, 18, 132),
                children: <Widget>[
                  const SectionLabel('绑定任务'),
                  const SizedBox(height: 10),
                  GlassCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    borderRadius: 18,
                    child: DropdownButtonFormField<String>(
                      value: validSelection ? _selectedTaskId : null,
                      decoration: const InputDecoration(
                        labelText: '关联今日任务',
                        prefixIcon: Icon(Icons.link_outlined),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                      ),
                      hint: const Text('选择一个复习任务'),
                      items: tasks
                          .map(
                            (task) => DropdownMenuItem<String>(
                              value: task.id,
                              child: Text(
                                task.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        setState(() => _selectedTaskId = value);
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                  GlassCard(
                    useBlur: true,
                    padding: const EdgeInsets.symmetric(
                      vertical: 28,
                      horizontal: 20,
                    ),
                    child: Column(
                      children: <Widget>[
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: Text(
                            _isFocusMode ? '专注计时' : '休息计时',
                            key: ValueKey<bool>(_isFocusMode),
                            style: const TextStyle(
                              color: AppPalette.secondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.7,
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: 226,
                          height: 226,
                          child: CustomPaint(
                            painter: _TimerRingPainter(progress: progress),
                            child: Center(
                              child: Text(
                                '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}',
                                style: const TextStyle(
                                  color: AppPalette.ink,
                                  fontSize: 50,
                                  height: 1,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: -1.5,
                                  fontFeatures: <FontFeature>[
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            IconButton.outlined(
                              tooltip: '重置',
                              onPressed: _reset,
                              icon: const Icon(Icons.replay_outlined),
                              color: AppPalette.secondary,
                            ),
                            const SizedBox(width: 18),
                            FilledButton.icon(
                              onPressed: _toggleTimer,
                              icon: Icon(
                                _isRunning
                                    ? Icons.pause_outlined
                                    : Icons.play_arrow_outlined,
                              ),
                              label: Text(_isRunning ? '暂停' : '开始'),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 30,
                                  vertical: 15,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '完成一轮后记录 25 分钟；记录会同步到本周进度。',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              const Positioned(
                top: 8,
                left: 14,
                right: 14,
                child: PageHeader(
                  title: '专注',
                  subtitle: '番茄钟与今日复习任务绑定',
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TimerRingPainter extends CustomPainter {
  const _TimerRingPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - 12) / 2;
    final background = Paint()
      ..color = Colors.black.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6;
    final foreground = Paint()
      ..color = AppPalette.accent
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 6;
    canvas.drawCircle(center, radius, background);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      foreground,
    );
  }

  @override
  bool shouldRepaint(covariant _TimerRingPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
