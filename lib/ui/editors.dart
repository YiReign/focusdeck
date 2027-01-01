import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../deck.dart';
import '../study.dart';
import 'design.dart';
import 'setup.dart';

void editTask(BuildContext context, Deck deck, [StudyTask? task]) {
  var title = task?.topic ?? '';
  var duration = (task?.minutes ?? 25).toString();
  var subject = deck.exam.subjects
      .where((s) => s.id == task?.subjectId)
      .firstOrNull;
  final tasks = deck.tasks;
  final original = tasks.indexWhere((t) => t.id == task?.id);
  var position = original < 0 ? tasks.length : original;
  final count = tasks.length + (task == null ? 1 : 0);
  final day = deck.today;
  String? error;
  showPanel<void>(
    context,
    task == null
        ? context.tr('Add task', '添加任务')
        : context.tr('Edit task', '编辑任务'),
    StatefulBuilder(
      builder: (context, update) {
        void save() {
          final minutes = int.tryParse(duration);
          if (title.trim().isEmpty ||
              minutes == null ||
              minutes < 1 ||
              minutes > 1440) {
            update(
              () => error = context.tr(
                'Enter a task and 1–1440 minutes.',
                '请填写任务名称和 1 到 1440 分钟的时长。',
              ),
            );
            return;
          }
          if (day != deck.today) {
            update(
              () => error = context.tr(
                'A new day started. Reopen the plan.',
                '日期已变更，请重新打开计划。',
              ),
            );
            return;
          }
          deck.putTask(title.trim(), minutes, subject, replace: task);
          final from = original < 0 ? count - 1 : original;
          if (from != position) deck.moveTask(from, position);
          Navigator.pop(context);
        }

        // The menu route keeps its items while the system theme can change.
        DropdownMenuItem<Subject> subjectItem(Subject? value) =>
            DropdownMenuItem(
              value: value,
              child: Builder(
                builder: (context) => Text(
                  value?.name ?? context.tr('No subject', '不选科目'),
                  style: context.bodyStyle,
                ),
              ),
            );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              initialValue: title,
              autofocus: task == null,
              onChanged: (v) => title = v,
              decoration: fieldDecoration(
                context,
                context.tr('Task name', '任务名称'),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: duration,
              onChanged: (v) => duration = v,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: fieldDecoration(
                context,
                context.tr('Duration', '时长'),
                suffix: context.tr('min', '分钟'),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<Subject>(
              initialValue: subject,
              isExpanded: true,
              elevation: 2,
              borderRadius: BorderRadius.circular(panelRadius),
              decoration: fieldDecoration(context, context.tr('Subject', '科目')),
              items: [
                subjectItem(null),
                for (final s in deck.exam.subjects) subjectItem(s),
              ],
              onChanged: (value) => update(() => subject = value),
            ),
            if (count > 1)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.tr(
                        'Position ${position + 1} of $count',
                        '顺序 ${position + 1} / $count',
                      ),
                      style: context.bodyStyle,
                    ),
                  ),
                  IconButton(
                    color: context.accent,
                    tooltip: context.tr('Move up', '上移'),
                    icon: const Icon(Icons.arrow_upward_rounded),
                    onPressed: position == 0
                        ? null
                        : () => update(() => position--),
                  ),
                  IconButton(
                    color: context.accent,
                    tooltip: context.tr('Move down', '下移'),
                    icon: const Icon(Icons.arrow_downward_rounded),
                    onPressed: position == count - 1
                        ? null
                        : () => update(() => position++),
                  ),
                ],
              ),
            if (error != null) Text(error!, style: context.linkStyle),
            const SizedBox(height: 16),
            ActionButton(context.tr('Save', '保存'), onTap: save),
            if (task != null)
              PlainAction(
                context.tr('Delete task', '删除任务'),
                onTap: () async {
                  final ok = await confirm(
                    context,
                    context.tr('Delete task?', '删除任务？'),
                    task.topic,
                    context.tr('Delete', '删除'),
                  );
                  if (ok && context.mounted) {
                    if (day == deck.today) deck.deleteTask(task);
                    Navigator.pop(context);
                  }
                },
              ),
          ],
        );
      },
    ),
  );
}

void openChapters(BuildContext context, Deck deck) {
  showPanel<void>(
    context,
    context.tr('Chapters', '章节'),
    ListenableBuilder(
      listenable: deck,
      builder: (context, _) => Column(
        children: [
          Text(
            context.tr(
              'Finished chapters leave the automatic plan. Tap a title to rename or delete it.',
              '已完成章节不再自动安排。点标题可重命名或删除。',
            ),
            style: context.captionStyle,
          ),
          if (deck.exam.subjects.isEmpty)
            PlainAction(
              context.tr('Choose courses', '选择课程'),
              onTap: () {
                final navigator = Navigator.of(context);
                navigator.pop();
                navigator.push(
                  MaterialPageRoute<void>(builder: (_) => SetupPage(deck)),
                );
              },
            ),
          for (final s in deck.exam.subjects)
            ExpansionTile(
              initiallyExpanded: s == deck.exam.subjects.first,
              tilePadding: EdgeInsets.zero,
              title: Text(
                '${s.name}   ${s.completedChapters}/${s.chapters.length}',
                style: context.sectionStyle,
              ),
              children: [
                if (s.chapters.isEmpty)
                  Text(
                    context.tr(
                      'Add a chapter to schedule it for review.',
                      '添加章节后会自动安排复习。',
                    ),
                    style: context.captionStyle,
                  ),
                for (final c in s.chapters)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Checkbox(
                      value: c.done,
                      onChanged: (_) => deck.toggleChapter(c),
                    ),
                    title: Text(
                      c.title,
                      style: context.type(
                        16,
                        color: c.done ? context.muted : context.ink,
                      ),
                    ),
                    trailing: Icon(
                      Icons.edit_outlined,
                      size: 18,
                      color: context.accent,
                    ),
                    onTap: () => _editChapter(context, deck, s, c),
                  ),
                PlainAction(
                  context.tr('Add chapter', '添加章节'),
                  icon: Icons.add_rounded,
                  onTap: () => _editChapter(context, deck, s),
                ),
              ],
            ),
        ],
      ),
    ),
  );
}

void _editChapter(
  BuildContext context,
  Deck deck,
  Subject subject, [
  Chapter? chapter,
]) {
  var title = chapter?.title ?? '';
  showPanel<void>(
    context,
    chapter == null
        ? context.tr('Add chapter', '添加章节')
        : context.tr('Edit chapter', '编辑章节'),
    StatefulBuilder(
      builder: (context, update) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            initialValue: title,
            autofocus: true,
            onChanged: (v) => update(() => title = v),
            decoration: fieldDecoration(
              context,
              context.tr('Chapter title', '章节标题'),
              error: title.isNotEmpty && title.trim().isEmpty
                  ? context.tr('Enter a chapter title.', '请输入章节标题。')
                  : null,
            ),
          ),
          const SizedBox(height: 16),
          ActionButton(
            context.tr('Save', '保存'),
            onTap: title.trim().isEmpty
                ? null
                : () {
                    deck.putChapter(subject, title.trim(), replace: chapter);
                    Navigator.pop(context);
                  },
          ),
          if (chapter != null)
            PlainAction(
              context.tr('Delete chapter', '删除章节'),
              onTap: () async {
                final ok = await confirm(
                  context,
                  context.tr('Delete chapter?', '删除章节？'),
                  chapter.title,
                  context.tr('Delete', '删除'),
                );
                if (ok && context.mounted) {
                  deck.deleteChapter(subject, chapter);
                  Navigator.pop(context);
                }
              },
            ),
        ],
      ),
    ),
  );
}
