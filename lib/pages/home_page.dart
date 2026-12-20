import 'dart:ui';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../widgets/glass_card.dart';

class HomePage extends StatelessWidget {
  const HomePage({required this.appState, super.key});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        return Stack(
          children: <Widget>[
            const Positioned(
              top: -90,
              right: -70,
              child: _GlowOrb(color: Color(0x335B67F1), size: 250),
            ),
            SafeArea(
              child: appState.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : CustomScrollView(
                      slivers: <Widget>[
                        SliverAppBar(
                          pinned: true,
                          backgroundColor: Colors.white.withOpacity(0.72),
                          surfaceTintColor: Colors.transparent,
                          flexibleSpace: ClipRect(
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                              child: const SizedBox.expand(),
                            ),
                          ),
                          title: const Text(
                            '今日计划',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          actions: <Widget>[
                            IconButton(
                              tooltip: '修改考试日期',
                              onPressed: () => _pickExamDate(context),
                              icon: const Icon(Icons.calendar_month_rounded),
                            ),
                            const SizedBox(width: 8),
                          ],
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
                          sliver: SliverList.list(
                            children: <Widget>[
                              _CountdownCard(appState: appState),
                              const SizedBox(height: 22),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Text(
                                    '今日复习',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                  Text(
                                    '共 ${AppState.dailyAvailableMinutes} 分钟',
                                    style: const TextStyle(
                                      color: Color(0xFF747A96),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              ...appState.tasks.map(
                                (task) => Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: _TaskCard(
                                    task: task,
                                    isDone: appState.completedTaskIds
                                        .contains(task.id),
                                    onChanged: (value) {
                                      appState.toggleTask(task, value ?? false);
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _pickExamDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: appState.examDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: '选择考试日期',
      cancelText: '取消',
      confirmText: '确定',
    );
    if (picked != null) {
      await appState.setExamDate(picked);
    }
  }
}

class _CountdownCard extends StatelessWidget {
  const _CountdownCard({required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    final date = appState.examDate;
    return GlassCard(
      color: const Color(0xFF5B67F1).withOpacity(0.92),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  '距离目标考试',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      TextSpan(
                        text: '${appState.daysUntilExam}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 42,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const TextSpan(
                        text: ' 天',
                        style: TextStyle(color: Colors.white, fontSize: 18),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${date.year} 年 ${date.month} 月 ${date.day} 日 · 虚构默认日期',
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
          const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 42),
        ],
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.isDone,
    required this.onChanged,
  });

  final StudyTask task;
  final bool isDone;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      color: isDone
          ? const Color(0xFFE8F7EF).withOpacity(0.88)
          : Colors.white.withOpacity(0.84),
      child: Row(
        children: <Widget>[
          Checkbox(value: isDone, onChanged: onChanged),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  task.subject,
                  style: const TextStyle(
                    color: Color(0xFF5B67F1),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 220),
                  style: Theme.of(context).textTheme.titleMedium!.copyWith(
                        fontWeight: FontWeight.w700,
                        decoration: isDone ? TextDecoration.lineThrough : null,
                        color: isDone
                            ? const Color(0xFF858A9F)
                            : const Color(0xFF24283E),
                      ),
                  child: Text(task.topic),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F1FA),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text('${task.minutes} 分钟'),
          ),
        ],
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
