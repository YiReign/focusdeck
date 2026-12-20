import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../widgets/glass_card.dart';

class FocusPage extends StatefulWidget {
  const FocusPage({
    required this.appState,
    required this.onReturnHome,
    super.key,
  });

  final AppState appState;
  final VoidCallback onReturnHome;

  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> {
  Timer? _timer;
  FocusFlowPhase? _renderedPhase;
  int _remainingSeconds = 0;
  int _timerTotalSeconds = 1;
  bool _isRunning = false;
  bool _recordSheetVisible = false;
  bool _showCorrectIdea = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        _syncPhase();
        _scheduleRecordSheet();
        final phase = widget.appState.flowPhase;
        return SafeArea(
          bottom: false,
          child: Stack(
            children: <Widget>[
              if (widget.appState.isLoading)
                const Center(child: CircularProgressIndicator())
              else
                ListView(
                  padding: const EdgeInsets.fromLTRB(18, 118, 18, 132),
                  children: <Widget>[
                    if (phase == FocusFlowPhase.idle) _buildIdle(context),
                    if (phase == FocusFlowPhase.focus) _buildFocus(context),
                    if (phase == FocusFlowPhase.record) _buildRecord(context),
                    if (phase == FocusFlowPhase.breakTime)
                      _buildBreak(context),
                    if (phase == FocusFlowPhase.review) _buildReview(context),
                    if (phase == FocusFlowPhase.done) _buildDone(context),
                  ],
                ),
              Positioned(
                top: 8,
                left: 14,
                right: 14,
                child: PageHeader(
                  title: '专注闭环',
                  subtitle: _phaseSubtitle(phase),
                  action: phase == FocusFlowPhase.idle
                      ? null
                      : TextButton(
                          onPressed: _exitFlow,
                          style: TextButton.styleFrom(
                            foregroundColor: AppPalette.secondary,
                          ),
                          child: const Text('退出流程'),
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildIdle(BuildContext context) {
    final tasks = widget.appState.tasks;
    final selected = widget.appState.selectedTask;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SectionLabel('选择今日任务'),
        const SizedBox(height: 10),
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          borderRadius: 18,
          child: DropdownButtonFormField<String>(
            value: selected?.id,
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
                    child: Text(task.label, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value == null) {
                return;
              }
              final task = tasks.firstWhere((item) => item.id == value);
              widget.appState.selectFocusTask(task);
            },
          ),
        ),
        const SizedBox(height: 20),
        GlassCard(
          useBlur: true,
          child: Column(
            children: <Widget>[
              const Icon(
                Icons.timer_outlined,
                size: 34,
                color: AppPalette.accent,
              ),
              const SizedBox(height: 12),
              Text(
                selected == null ? '从今日计划开始一轮专注' : selected.label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                '完成后会依次记录错题、休息并回看到期错题。',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (selected != null) ...<Widget>[
                const SizedBox(height: 20),
                _DurationControl(
                  minutes: widget.appState.focusDurationMinutes,
                  enabled: true,
                  onChanged: widget.appState.setFocusDuration,
                ),
              ],
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: selected == null
                    ? null
                    : widget.appState.startSelectedFocusFlow,
                icon: const Icon(Icons.play_arrow_outlined),
                label: const Text('进入专注'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFocus(BuildContext context) {
    final task = widget.appState.selectedTask;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _TaskBindingCard(task: task),
        const SizedBox(height: 18),
        _TimerCard(
          label: '专注计时',
          remainingSeconds: _remainingSeconds,
          totalSeconds: _timerTotalSeconds,
          isRunning: _isRunning,
          onToggle: _toggleTimer,
          secondary: TextButton(
            onPressed: _remainingSeconds < _timerTotalSeconds
                ? _finishEarly
                : null,
            child: const Text('提前结束并记录'),
          ),
          footer: _DurationControl(
            minutes: widget.appState.focusDurationMinutes,
            enabled: !_isRunning,
            onChanged: _changeFocusDuration,
          ),
        ),
      ],
    );
  }

  Widget _buildRecord(BuildContext context) {
    return GlassCard(
      useBlur: true,
      child: Column(
        children: <Widget>[
          const Icon(
            Icons.edit_note_outlined,
            size: 36,
            color: AppPalette.accent,
          ),
          const SizedBox(height: 12),
          Text('记录这节的错题', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            '已记录 ${widget.appState.flowFocusMinutes} 分钟专注。',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _buildBreak(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _TaskBindingCard(task: widget.appState.selectedTask),
        const SizedBox(height: 18),
        _TimerCard(
          label: '休息倒计时',
          remainingSeconds: _remainingSeconds,
          totalSeconds: _timerTotalSeconds,
          isRunning: _isRunning,
          onToggle: _toggleTimer,
          secondary: TextButton(
            onPressed: _finishBreak,
            child: Text(_isRunning ? '结束休息' : '跳过休息'),
          ),
          footer: _BreakDurationControl(
            minutes: widget.appState.breakDurationMinutes,
            enabled: !_isRunning,
            onChanged: _changeBreakDuration,
          ),
        ),
      ],
    );
  }

  Widget _buildReview(BuildContext context) {
    final mistake = widget.appState.currentDueMistake;
    if (mistake == null) {
      return GlassCard(
        child: Text(
          '暂无到期错题，正在整理本轮总结。',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionLabel(
          '到期错题回看',
          trailing: Text(
            '队列 ${widget.appState.dueMistakes.length} 题',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        const SizedBox(height: 10),
        GlassCard(
          useBlur: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                mistake.subject,
                style: const TextStyle(
                  color: AppPalette.accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                mistake.summary,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(
                  () => _showCorrectIdea = !_showCorrectIdea,
                ),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppPalette.accent.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppPalette.accent.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Text(
                    _showCorrectIdea
                        ? '正确思路：${mistake.correctIdea}'
                        : '点击查看正确思路',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _retryMistake,
                      child: const Text('还不熟'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: _rememberMistake,
                      child: const Text('记住了'),
                    ),
                  ),
                ],
              ),
              Center(
                child: TextButton(
                  onPressed: widget.appState.skipReviewQueue,
                  child: const Text('跳过队列'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDone(BuildContext context) {
    return GlassCard(
      useBlur: true,
      child: Column(
        children: <Widget>[
          const Icon(
            Icons.check_circle_outline,
            size: 42,
            color: AppPalette.accent,
          ),
          const SizedBox(height: 12),
          Text('本轮完成', style: Theme.of(context).textTheme.titleLarge),
          if (widget.appState.flowHadNoDueMistakes) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              '暂无到期错题',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 22),
          Row(
            children: <Widget>[
              Expanded(
                child: _SummaryMetric(
                  value: '${widget.appState.flowFocusMinutes}',
                  label: '专注分钟',
                ),
              ),
              Expanded(
                child: _SummaryMetric(
                  value: '${widget.appState.flowMistakesRecorded}',
                  label: '记录错题',
                ),
              ),
              Expanded(
                child: _SummaryMetric(
                  value: '${widget.appState.flowMistakesReviewed}',
                  label: '复习错题',
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _returnToPlan,
              icon: const Icon(Icons.today_outlined),
              label: const Text('回到今日计划'),
            ),
          ),
        ],
      ),
    );
  }

  void _syncPhase() {
    final phase = widget.appState.flowPhase;
    if (_renderedPhase == phase) {
      return;
    }
    _timer?.cancel();
    _isRunning = false;
    _renderedPhase = phase;
    _showCorrectIdea = false;
    if (phase == FocusFlowPhase.focus) {
      _timerTotalSeconds = widget.appState.focusDurationMinutes * 60;
      _remainingSeconds = _timerTotalSeconds;
    } else if (phase == FocusFlowPhase.breakTime) {
      _timerTotalSeconds = widget.appState.breakDurationMinutes * 60;
      _remainingSeconds = _timerTotalSeconds;
    }
  }

  void _scheduleRecordSheet() {
    if (widget.appState.flowPhase != FocusFlowPhase.record ||
        _recordSheetVisible) {
      return;
    }
    _recordSheetVisible = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _showRecordSheet());
  }

  Future<void> _showRecordSheet() async {
    if (!mounted || widget.appState.flowPhase != FocusFlowPhase.record) {
      _recordSheetVisible = false;
      return;
    }
    final summaryController = TextEditingController();
    final ideaController = TextEditingController();
    var showValidation = false;
    final result = await showModalBottomSheet<_RecordPromptResult>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: AppPalette.background,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) => Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              20 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    '记录这节的错题',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '科目已预填：${widget.appState.selectedTask?.subject ?? '未选择'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: summaryController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: '题目摘要',
                      errorText: showValidation &&
                              summaryController.text.trim().isEmpty
                          ? '请填写题目摘要'
                          : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: ideaController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: '正确思路',
                      errorText: showValidation &&
                              ideaController.text.trim().isEmpty
                          ? '请填写正确思路'
                          : null,
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () {
                      final summary = summaryController.text.trim();
                      final correctIdea = ideaController.text.trim();
                      if (summary.isEmpty || correctIdea.isEmpty) {
                        setSheetState(() => showValidation = true);
                        return;
                      }
                      Navigator.pop(
                        sheetContext,
                        _RecordPromptResult.save(summary, correctIdea),
                      );
                    },
                    child: const Text('保存并休息'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(
                      sheetContext,
                      const _RecordPromptResult.skip(),
                    ),
                    child: const Text('跳过'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(
                      sheetContext,
                      const _RecordPromptResult.exit(),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppPalette.secondary,
                    ),
                    child: const Text('退出流程'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    summaryController.dispose();
    ideaController.dispose();
    _recordSheetVisible = false;
    if (!mounted || widget.appState.flowPhase != FocusFlowPhase.record) {
      return;
    }
    if (result?.shouldExit == true) {
      widget.appState.exitFocusFlow();
      widget.onReturnHome();
    } else if (result == null || result.summary == null) {
      widget.appState.beginBreak();
    } else {
      await widget.appState.saveFlowMistake(
        summary: result.summary!,
        correctIdea: result.correctIdea!,
      );
    }
  }

  String _phaseSubtitle(FocusFlowPhase phase) {
    return switch (phase) {
      FocusFlowPhase.idle => '选择任务，开始一次完整复习循环',
      FocusFlowPhase.focus => '1 / 5 · 绑定任务专注',
      FocusFlowPhase.record => '2 / 5 · 记录本节错题',
      FocusFlowPhase.breakTime => '3 / 5 · 短暂休息',
      FocusFlowPhase.review => '4 / 5 · 回看到期错题',
      FocusFlowPhase.done => '5 / 5 · 更新计划与进度',
    };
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
        return;
      }
      timer.cancel();
      setState(() {
        _remainingSeconds = 0;
        _isRunning = false;
      });
      if (widget.appState.flowPhase == FocusFlowPhase.focus) {
        _completeFocus();
      } else if (widget.appState.flowPhase == FocusFlowPhase.breakTime) {
        widget.appState.beginReviewQueue();
      }
    });
  }

  void _changeFocusDuration(int minutes) {
    widget.appState.setFocusDuration(minutes);
    setState(() {
      _timerTotalSeconds = minutes * 60;
      _remainingSeconds = _timerTotalSeconds;
    });
  }

  void _changeBreakDuration(int minutes) {
    widget.appState.setBreakDuration(minutes);
    setState(() {
      _timerTotalSeconds = minutes * 60;
      _remainingSeconds = _timerTotalSeconds;
    });
  }

  Future<void> _completeFocus() async {
    final elapsedSeconds = _timerTotalSeconds - _remainingSeconds;
    final minutes = elapsedSeconds == 0 ? 0 : (elapsedSeconds + 59) ~/ 60;
    await widget.appState.finishFocus(minutes);
  }

  Future<void> _finishEarly() async {
    _timer?.cancel();
    setState(() => _isRunning = false);
    await _completeFocus();
  }

  Future<void> _finishBreak() async {
    _timer?.cancel();
    setState(() => _isRunning = false);
    await widget.appState.beginReviewQueue();
  }

  Future<void> _rememberMistake() async {
    setState(() => _showCorrectIdea = false);
    await widget.appState.rememberCurrentMistake();
  }

  Future<void> _retryMistake() async {
    setState(() => _showCorrectIdea = false);
    await widget.appState.retryCurrentMistakeTomorrow();
  }

  Future<void> _exitFlow() async {
    _timer?.cancel();
    if (widget.appState.flowPhase == FocusFlowPhase.focus) {
      final elapsedSeconds = _timerTotalSeconds - _remainingSeconds;
      final minutes = elapsedSeconds == 0 ? 0 : (elapsedSeconds + 59) ~/ 60;
      await widget.appState.exitFocusAndRecord(minutes);
    } else {
      widget.appState.exitFocusFlow();
    }
    if (!mounted) {
      return;
    }
    widget.onReturnHome();
  }

  void _returnToPlan() {
    widget.appState.exitFocusFlow();
    widget.onReturnHome();
  }
}

class _RecordPromptResult {
  const _RecordPromptResult.save(this.summary, this.correctIdea)
      : shouldExit = false;

  const _RecordPromptResult.skip()
      : summary = null,
        correctIdea = null,
        shouldExit = false;

  const _RecordPromptResult.exit()
      : summary = null,
        correctIdea = null,
        shouldExit = true;

  final String? summary;
  final String? correctIdea;
  final bool shouldExit;
}

class _TaskBindingCard extends StatelessWidget {
  const _TaskBindingCard({required this.task});

  final StudyTask? task;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      borderRadius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: <Widget>[
          const Icon(Icons.link_outlined, color: AppPalette.accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  task?.subject ?? '未选择科目',
                  style: const TextStyle(
                    color: AppPalette.accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  task?.topic ?? '请返回今日计划选择任务',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimerCard extends StatelessWidget {
  const _TimerCard({
    required this.label,
    required this.remainingSeconds,
    required this.totalSeconds,
    required this.isRunning,
    required this.onToggle,
    required this.secondary,
    required this.footer,
  });

  final String label;
  final int remainingSeconds;
  final int totalSeconds;
  final bool isRunning;
  final VoidCallback onToggle;
  final Widget secondary;
  final Widget footer;

  @override
  Widget build(BuildContext context) {
    final progress =
        1.0 - (remainingSeconds / math.max(1, totalSeconds));
    final minutes = remainingSeconds ~/ 60;
    final seconds = remainingSeconds % 60;
    return GlassCard(
      useBlur: true,
      padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 18),
      child: Column(
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              color: AppPalette.secondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: 220,
            height: 220,
            child: CustomPaint(
              painter: _TimerRingPainter(progress: progress),
              child: Center(
                child: Text(
                  '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}',
                  style: const TextStyle(
                    color: AppPalette.ink,
                    fontSize: 48,
                    height: 1,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -1.5,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: onToggle,
            icon: Icon(
              isRunning ? Icons.pause_outlined : Icons.play_arrow_outlined,
            ),
            label: Text(isRunning ? '暂停' : '开始'),
          ),
          secondary,
          const SizedBox(height: 12),
          const HairlineDivider(),
          const SizedBox(height: 14),
          footer,
        ],
      ),
    );
  }
}

class _DurationControl extends StatelessWidget {
  const _DurationControl({
    required this.minutes,
    required this.enabled,
    required this.onChanged,
  });

  final int minutes;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Wrap(
          spacing: 8,
          children: <int>[15, 25, 40]
              .map(
                (value) => ChoiceChip(
                  label: Text('$value 分'),
                  selected: minutes == value,
                  onSelected: enabled ? (_) => onChanged(value) : null,
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            IconButton(
              tooltip: '减少专注时间',
              onPressed: enabled && minutes > 1
                  ? () => onChanged(minutes - 1)
                  : null,
              icon: const Icon(Icons.remove_circle_outline),
            ),
            SizedBox(
              width: 86,
              child: Text(
                '自定义 $minutes 分',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            IconButton(
              tooltip: '增加专注时间',
              onPressed: enabled && minutes < 50
                  ? () => onChanged(minutes + 1)
                  : null,
              icon: const Icon(Icons.add_circle_outline),
            ),
          ],
        ),
      ],
    );
  }
}

class _BreakDurationControl extends StatelessWidget {
  const _BreakDurationControl({
    required this.minutes,
    required this.enabled,
    required this.onChanged,
  });

  final int minutes;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        IconButton(
          tooltip: '减少休息时间',
          onPressed:
              enabled && minutes > 1 ? () => onChanged(minutes - 1) : null,
          icon: const Icon(Icons.remove_circle_outline),
        ),
        SizedBox(
          width: 100,
          child: Text(
            '休息 $minutes 分钟',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        IconButton(
          tooltip: '增加休息时间',
          onPressed:
              enabled && minutes < 15 ? () => onChanged(minutes + 1) : null,
          icon: const Icon(Icons.add_circle_outline),
        ),
      ],
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          value,
          style: const TextStyle(
            color: AppPalette.ink,
            fontSize: 25,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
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
