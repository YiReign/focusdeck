import 'dart:async';
import 'dart:math' as math;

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
          SnackBar(content: Text(_isFocusMode ? '休息结束，准备下一轮吧' : '专注完成，休息 5 分钟吧')),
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
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
            children: <Widget>[
              const PageHeader(title: '专注', subtitle: '一次只做好一件事'),
              const SizedBox(height: 8),
              GlassCard(
                child: DropdownButtonFormField<String>(
                  value: validSelection ? _selectedTaskId : null,
                  decoration: const InputDecoration(
                    labelText: '关联今日任务',
                    prefixIcon: Icon(Icons.link_rounded),
                    border: OutlineInputBorder(),
                  ),
                  hint: const Text('选择一个复习任务'),
                  items: tasks
                      .map(
                        (task) => DropdownMenuItem<String>(
                          value: task.id,
                          child: Text(task.label, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => _selectedTaskId = value),
                ),
              ),
              const SizedBox(height: 24),
              GlassCard(
                padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
                child: Column(
                  children: <Widget>[
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: Text(
                        _isFocusMode ? '专注时间' : '休息时间',
                        key: ValueKey<bool>(_isFocusMode),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF5B67F1),
                            ),
                      ),
                    ),
                    const SizedBox(height: 26),
                    SizedBox(
                      width: 230,
                      height: 230,
                      child: CustomPaint(
                        painter: _TimerRingPainter(progress: progress),
                        child: Center(
                          child: Text(
                            '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}',
                            style: const TextStyle(
                              fontSize: 50,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        IconButton.filledTonal(
                          tooltip: '重置',
                          onPressed: _reset,
                          icon: const Icon(Icons.replay_rounded),
                        ),
                        const SizedBox(width: 18),
                        FilledButton.icon(
                          onPressed: _toggleTimer,
                          icon: Icon(_isRunning
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded),
                          label: Text(_isRunning ? '暂停' : '开始'),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 28,
                              vertical: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                '完成一轮专注后，会自动记录 25 分钟到本周进度。',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF747A96)),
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
    final radius = (size.shortestSide - 16) / 2;
    final background = Paint()
      ..color = const Color(0xFFE4E6F3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12;
    final foreground = Paint()
      ..color = const Color(0xFF5B67F1)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 12;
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
  bool shouldRepaint(covariant _TimerRingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
