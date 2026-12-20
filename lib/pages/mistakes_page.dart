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
          child: Stack(
            children: <Widget>[
              ListView(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 100),
                children: <Widget>[
                  const PageHeader(
                    title: '错题本',
                    subtitle: '按 1 / 3 / 7 / 14 天节奏回顾',
                  ),
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF4D8),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Row(
                      children: <Widget>[
                        Icon(Icons.info_outline_rounded, color: Color(0xFF936A00)),
                        SizedBox(width: 10),
                        Expanded(child: Text('带“虚构示例”标签的内容仅用于演示，不属于任何真实学生。')),
                      ],
                    ),
                  ),
                  if (mistakes.isEmpty)
                    const GlassCard(
                      child: Center(child: Text('还没有错题，点击下方按钮添加。')),
                    )
                  else
                    ...mistakes.map(
                      (mistake) => Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _MistakeCard(
                          mistake: mistake,
                          today: appState.today,
                          onReviewed: () => appState.reviewMistake(mistake),
                        ),
                      ),
                    ),
                ],
              ),
              Positioned(
                right: 20,
                bottom: 20,
                child: FloatingActionButton.extended(
                  onPressed: () => _showAddDialog(context),
                  icon: const Icon(Icons.add_rounded),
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
    final summaryController = TextEditingController();
    final ideaController = TextEditingController();
    var subject = '数学';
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
                      items: AppState.subjectWeights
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
                      decoration: const InputDecoration(
                        labelText: '题目摘要',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: ideaController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: '正确思路',
                        border: OutlineInputBorder(),
                      ),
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

class _MistakeCard extends StatelessWidget {
  const _MistakeCard({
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
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFE6E9FF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  mistake.subject,
                  style: const TextStyle(
                    color: Color(0xFF4D59CB),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (mistake.isDemo) ...<Widget>[
                const SizedBox(width: 8),
                const Text(
                  '虚构示例',
                  style: TextStyle(color: Color(0xFF936A00), fontSize: 12),
                ),
              ],
              const Spacer(),
              Text(
                isDue ? '今天复习' : '${mistake.nextReview.month}/${mistake.nextReview.day} 复习',
                style: TextStyle(
                  color: isDue ? const Color(0xFFD05252) : const Color(0xFF747A96),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            mistake.summary,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 10),
          Text(
            '正确思路：${mistake.correctIdea}',
            style: const TextStyle(color: Color(0xFF646A83), height: 1.5),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonalIcon(
              onPressed: onReviewed,
              icon: const Icon(Icons.check_rounded),
              label: const Text('已复习'),
            ),
          ),
        ],
      ),
    );
  }
}
