import 'dart:ui';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../widgets/glass_card.dart';
import 'settings_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    required this.appState,
    required this.onStartFocus,
    super.key,
  });

  final AppState appState;
  final VoidCallback onStartFocus;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        return SafeArea(
          bottom: false,
          child: Stack(
            children: <Widget>[
              if (appState.isLoading)
                const Center(child: CircularProgressIndicator())
              else
                ListView(
                  padding: const EdgeInsets.fromLTRB(18, 118, 18, 132),
                  children: <Widget>[
                    _CountdownSection(
                      appState: appState,
                      onEdit: () => _openSettings(context),
                    ),
                    const SizedBox(height: 28),
                    SectionLabel(
                      '今日复习',
                      trailing: Text(
                        '按科目权重 · ${appState.dailyMinutes} 分钟',
                        style: const TextStyle(
                          color: AppPalette.secondary,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '选任务 → 专注 → 记错题 → 休息 → 回看到期错题。',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 14),
                    GlassCard(
                      padding: EdgeInsets.zero,
                      borderRadius: 18,
                      child: Column(
                        children: List<Widget>.generate(appState.tasks.length,
                            (index) {
                          final task = appState.tasks[index];
                          return Column(
                            children: <Widget>[
                              _TaskRow(
                                task: task,
                                isDone: appState.completedTaskIds.contains(task.id),
                                onChanged: (value) {
                                  appState.toggleTask(task, value ?? false);
                                },
                                onStart: () {
                                  appState.beginFocusFlow(task);
                                  onStartFocus();
                                },
                              ),
                              if (index != appState.tasks.length - 1)
                                const HairlineDivider(indent: 54),
                            ],
                          );
                        }),
                      ),
                    ),
                  ],
                ),
              Positioned(
                top: 8,
                left: 14,
                right: 14,
                child: PageHeader(
                  title: '今日计划',
                  subtitle: '按薄弱科目权重生成复习安排',
                  action: IconButton(
                    tooltip: '编辑考试设置',
                    onPressed: appState.isLoading
                        ? null
                        : () => _openSettings(context),
                    icon: const Icon(Icons.tune_outlined),
                    color: AppPalette.accent,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openSettings(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsPage(appState: appState),
      ),
    );
  }
}

class _CountdownSection extends StatelessWidget {
  const _CountdownSection({required this.appState, required this.onEdit});

  final AppState appState;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final date = appState.examDate;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          appState.examName,
          style: const TextStyle(
            color: AppPalette.secondary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.7,
          ),
        ),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(
            children: <InlineSpan>[
              TextSpan(
                text: '${appState.daysUntilExam}',
                style: const TextStyle(
                  color: AppPalette.ink,
                  fontSize: 52,
                  height: 1.1,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -2,
                  fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                ),
              ),
              const TextSpan(
                text: ' 天',
                style: TextStyle(
                  color: AppPalette.secondary,
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '${date.year} 年 ${date.month} 月 ${date.day} 日',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            TextButton.icon(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 17),
              label: const Text('编辑考试'),
              style: TextButton.styleFrom(
                foregroundColor: AppPalette.accent,
                visualDensity: VisualDensity.compact,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const HairlineDivider(),
      ],
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    required this.task,
    required this.isDone,
    required this.onChanged,
    required this.onStart,
  });

  final StudyTask task;
  final bool isDone;
  final ValueChanged<bool?> onChanged;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      color: isDone
          ? AppPalette.accent.withValues(alpha: 0.055)
          : Colors.transparent,
      padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
      child: Row(
        children: <Widget>[
          Checkbox(value: isDone, onChanged: onChanged),
          const SizedBox(width: 2),
          SizedBox(
            width: 42,
            child: Text(
              task.subject,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppPalette.accent,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 180),
              style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                    decoration: isDone ? TextDecoration.lineThrough : null,
                    color: isDone ? AppPalette.secondary : AppPalette.ink,
                  ),
              child: Text(
                task.topic,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '${task.minutes} 分',
            style: const TextStyle(
              color: AppPalette.secondary,
              fontSize: 13,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 6),
          TextButton(
            onPressed: onStart,
            style: TextButton.styleFrom(
              foregroundColor: AppPalette.accent,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: const Text('开始专注'),
          ),
        ],
      ),
    );
  }
}
