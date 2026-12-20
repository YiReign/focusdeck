import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../widgets/glass_card.dart';

class ProgressPage extends StatelessWidget {
  const ProgressPage({required this.appState, super.key});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        final week = _weekRecords();
        final completed =
            week.fold<int>(0, (sum, item) => sum + item.completedTasks);
        final focus = week.fold<int>(0, (sum, item) => sum + item.focusMinutes);
        final streak = _streakDays();
        return SafeArea(
          bottom: false,
          child: Stack(
            children: <Widget>[
              ListView(
                padding: const EdgeInsets.fromLTRB(18, 118, 18, 132),
                children: <Widget>[
                  const SectionLabel('本周汇总'),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 72,
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: _Metric(value: '$completed', label: '完成任务'),
                        ),
                        const _MetricDivider(),
                        Expanded(
                          child: _Metric(value: '$focus', label: '专注分钟'),
                        ),
                        const _MetricDivider(),
                        Expanded(
                          child: _Metric(value: '$streak', label: '连续天数'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const HairlineDivider(),
                  const SizedBox(height: 26),
                  const SectionLabel('每日任务完成率'),
                  const SizedBox(height: 12),
                  GlassCard(
                    useBlur: true,
                    borderRadius: 20,
                    padding: const EdgeInsets.fromLTRB(14, 22, 14, 16),
                    child: SizedBox(
                      height: 196,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: week
                            .map(
                              (record) => Expanded(
                                child: _DayBar(record: record),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Icon(
                        Icons.info_outline,
                        size: 18,
                        color: AppPalette.secondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '前六天为虚构演示记录；今日任务、专注时长和连续天数来自本机操作。',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const Positioned(
                top: 8,
                left: 14,
                right: 14,
                child: PageHeader(
                  title: '本周进度',
                  subtitle: '查看任务、专注时长与连续完成记录',
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<DailyRecord> _weekRecords() {
    final byDate = <String, DailyRecord>{
      for (final record in appState.records) record.dateKey: record,
    };
    return List<DailyRecord>.generate(7, (index) {
      final date = appState.today.subtract(Duration(days: 6 - index));
      return byDate[dateKey(date)] ??
          DailyRecord(
            dateKey: dateKey(date),
            plannedTasks: 0,
            completedTasks: 0,
            focusMinutes: 0,
          );
    });
  }

  int _streakDays() {
    final byDate = <String, DailyRecord>{
      for (final record in appState.records) record.dateKey: record,
    };
    var streak = 0;
    for (var offset = 0; offset < 365; offset++) {
      final key = dateKey(appState.today.subtract(Duration(days: offset)));
      final record = byDate[key];
      if (record == null ||
          (record.completedTasks == 0 && record.focusMinutes == 0)) {
        break;
      }
      streak++;
    }
    return streak;
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Text(
          value,
          style: const TextStyle(
            color: AppPalette.ink,
            fontSize: 27,
            height: 1.05,
            fontWeight: FontWeight.w600,
            fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 7),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 0.5,
      height: 46,
      color: Colors.black.withValues(alpha: 0.08),
    );
  }
}

class _DayBar extends StatelessWidget {
  const _DayBar({required this.record});

  final DailyRecord record;

  @override
  Widget build(BuildContext context) {
    final parts = record.dateKey.split('-');
    final ratio = record.plannedTasks == 0
        ? 0.0
        : math.min(1.0, record.completedTasks / record.plannedTasks);
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: <Widget>[
        Text(
          '${(ratio * 100).round()}%',
          style: const TextStyle(
            color: AppPalette.secondary,
            fontSize: 10,
            fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 6),
        AnimatedContainer(
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
          width: 18,
          height: 18 + ratio * 112,
          decoration: BoxDecoration(
            color: ratio == 0
                ? Colors.black.withValues(alpha: 0.08)
                : AppPalette.accent,
            borderRadius: BorderRadius.circular(9),
          ),
        ),
        const SizedBox(height: 9),
        Text(
          '${int.parse(parts[2])}日',
          style: const TextStyle(
            color: AppPalette.secondary,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}
