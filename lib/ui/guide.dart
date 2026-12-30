import 'package:material_ui/material_ui.dart';

import 'design.dart';

/// Checks only reflect completed actions. Choosing a grade alone doesn't
/// finish the third step: a real plan has to exist first.
class GuideSteps extends StatelessWidget {
  const GuideSteps(this.completed, {super.key, this.coursesOnly = false});
  final int completed;
  final bool coursesOnly;

  @override
  Widget build(BuildContext context) {
    final labels = [
      context.tr('Region', '地区'),
      context.tr('Book', '教材'),
      context.tr('Plan', '计划'),
      if (!coursesOnly) ...[
        context.tr('Start', '开始'),
        context.tr('Done', '完成'),
      ],
    ];
    return Row(
      children: [
        for (final (i, label) in labels.indexed)
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 4,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: i < completed ? context.accent : context.track,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (i < completed)
                        Icon(
                          Icons.check_rounded,
                          color: context.accent,
                          size: 14,
                        ),
                      Text(
                        label,
                        style: context.type(
                          12,
                          weight: i == completed
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: i <= completed
                              ? context.accent
                              : context.muted,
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
  }
}
