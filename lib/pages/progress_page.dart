import 'dart:math' as math;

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
        final completed = week.fold<int>(0, (sum, item) => sum + item.completedTasks);
        final focus = week.fold<int>(0, (sum, item) => sum + item.focusMinutes);
        final streak = _streakDays();
        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
            children: <Widget>[
              const PageHeader(title: '本周进度', subtitle: '看见每天积累的力量'),
              const SizedBox(height: 6),
              const Text(
                '前六天统计为虚构演示数据，今日数据来自你的实际操作。',
                style: TextStyle(color: Color(0xFF936A00), fontSize: 12),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _MetricCard(
                      icon: Icons.task_alt_rounded,
                      value: '$completed',
                      label: '完成任务',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricCard(
                      icon: Icons.timer_rounded,
                      value: '$focus',
                      label: '专注分钟',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricCard(
                      icon: Icons.local_fire_department_rounded,
                      value: '$streak',
                      label: '连续天数',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '每日任务完成率',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      height: 190,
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
                  ],
                ),
              ),
              const SizedBox(height: 18),
              GlassCard(
                color: const Color(0xFFE9ECFF).withOpacity(0.85),
                child: const Row(
                  children: <Widget>[
                    Icon(Icons.lightbulb_rounded, color: Color(0xFF5B67F1)),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '稳定完成比临时冲刺更重要。明天也为自己留一小段专注时间吧。',
                        style: TextStyle(height: 1.45),
                      ),
                    ),
                  ],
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
      if (record == null || (record.completedTasks == 0 && record.focusMinutes == 0)) {
        break;
      }
      streak++;
    }
    return streak;
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Column(
        children: <Widget>[
          Icon(icon, color: const Color(0xFF5B67F1)),
          const SizedBox(height: 7),
          Text(
            value,
            style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Color(0xFF747A96)),
          ),
        ],
      ),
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
        Text('${(ratio * 100).round()}%', style: const TextStyle(fontSize: 10)),
        const SizedBox(height: 6),
        AnimatedContainer(
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
          width: 22,
          height: 20 + ratio * 110,
          decoration: BoxDecoration(
            color: ratio == 0 ? const Color(0xFFE1E3EE) : const Color(0xFF5B67F1),
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        const SizedBox(height: 8),
        Text('${int.parse(parts[2])}日', style: const TextStyle(fontSize: 11)),
      ],
    );
  }
}
