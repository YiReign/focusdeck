import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../widgets/glass_card.dart';

class MistakesPage extends StatelessWidget {
  const MistakesPage({required this.appState, super.key});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        final mistakes = <MistakeEntry>[...appState.mistakes]
          ..sort((a, b) => a.nextReview.compareTo(b.nextReview));
        return SafeArea(
          bottom: false,
          child: Stack(
            children: <Widget>[
              ListView(
                padding: const EdgeInsets.fromLTRB(18, 118, 18, 150),
                children: <Widget>[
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
                          '标注“示例”的内容仅用于展示复习流程，不属于真实学生。',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '保存错题后自动安排下一次回看，避免只记录、不复习。',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 22),
                  SectionLabel(
                    '按复习日期排序',
                    trailing: Text(
                      '共 ${mistakes.length} 题',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (mistakes.isEmpty)
                    GlassCard(
                      borderRadius: 18,
                      child: Text(
                        '还没有错题。添加后会按 1 / 3 / 7 / 14 天安排回看。',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    )
                  else
                    GlassCard(
                      padding: EdgeInsets.zero,
                      borderRadius: 18,
                      child: Column(
                        children: List<Widget>.generate(mistakes.length, (index) {
                          final mistake = mistakes[index];
                          return Column(
                            children: <Widget>[
                              _MistakeRow(
                                mistake: mistake,
                                today: appState.today,
                                onReviewed: () {
                                  appState.reviewMistake(mistake);
                                },
                              ),
                              if (index != mistakes.length - 1)
                                const HairlineDivider(indent: 16),
                            ],
                          );
                        }),
                      ),
                    ),
                ],
              ),
              const Positioned(
                top: 8,
                left: 14,
                right: 14,
                child: PageHeader(
                  title: '错题本',
                  subtitle: '按 1 / 3 / 7 / 14 天间隔复习',
                ),
              ),
              Positioned(
                right: 20,
                bottom: 106,
                child: FloatingActionButton.extended(
                  onPressed: appState.subjects.isEmpty
                      ? null
                      : () => _showAddDialog(context),
                  backgroundColor: AppPalette.accent,
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.add),
                  label: const Text('添加错题'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showAddDialog(BuildContext context) async {
    if (appState.subjects.isEmpty) {
      return;
    }
    final summaryController = TextEditingController();
    final ideaController = TextEditingController();
    var subject = appState.subjects.first.name;
    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('添加错题'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    DropdownButtonFormField<String>(
                      value: subject,
                      decoration: const InputDecoration(labelText: '科目'),
                      items: appState.subjects
                          .map(
                            (item) => DropdownMenuItem<String>(
                              value: item.name,
                              child: Text(item.name),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => subject = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: summaryController,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: '题目摘要'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: ideaController,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: '正确思路'),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () {
                    final valid = summaryController.text.trim().isNotEmpty &&
                        ideaController.text.trim().isNotEmpty;
                    if (valid) {
                      Navigator.pop(dialogContext, true);
                    }
                  },
                  child: const Text('保存'),
                ),
              ],
            );
          },
        );
      },
    );
    if (shouldSave == true) {
      await appState.addMistake(
        subject: subject,
        summary: summaryController.text.trim(),
        correctIdea: ideaController.text.trim(),
      );
    }
    summaryController.dispose();
    ideaController.dispose();
  }
}

class _MistakeRow extends StatelessWidget {
  const _MistakeRow({
    required this.mistake,
    required this.today,
    required this.onReviewed,
  });

  final MistakeEntry mistake;
  final DateTime today;
  final VoidCallback onReviewed;

  @override
  Widget build(BuildContext context) {
    final isDue = !mistake.nextReview.isAfter(today);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 15, 12, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                mistake.subject,
                style: const TextStyle(
                  color: AppPalette.accent,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (mistake.isDemo) ...<Widget>[
                const SizedBox(width: 8),
                const Text(
                  '示例',
                  style: TextStyle(
                    color: AppPalette.secondary,
                    fontSize: 12,
                  ),
                ),
              ],
              const Spacer(),
              Text(
                isDue
                    ? '今天复习'
                    : '${mistake.nextReview.month}/${mistake.nextReview.day} 复习',
                style: TextStyle(
                  color: isDue ? AppPalette.accent : AppPalette.secondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            mistake.summary,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            '正确思路：${mistake.correctIdea}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onReviewed,
              icon: const Icon(Icons.check_circle_outline, size: 18),
              label: const Text('已复习'),
              style: TextButton.styleFrom(
                foregroundColor: AppPalette.accent,
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
