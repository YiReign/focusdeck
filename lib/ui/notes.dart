import 'package:flutter/material.dart';

import '../deck.dart';
import '../session.dart';
import '../study.dart';
import 'design.dart';
import 'focus.dart';

class NotesPage extends StatelessWidget {
  const NotesPage(this.deck, {super.key});

  final Deck deck;

  @override
  Widget build(BuildContext context) {
    final due = deck.dueNotes;
    final upcoming = deck.notes.where((m) => !m.isDue(deck.today)).toList()
      ..sort((a, b) => a.due.compareTo(b.due));
    void create() => showPanel<void>(context, '新增错题', _NoteEditor(deck));
    // A single lazy list keeps long notebooks inexpensive to scroll.
    return ListView.builder(
      padding: contentInsets(context, flow: false),
      itemCount: 2 + due.length + upcoming.length,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Heading(
                '错题',
                large: true,
                trailing: PlainAction('新增错题', icon: Icons.add_rounded, onTap: create),
              ),
              const SizedBox(height: 22),
              Glass(
                accent: true,
                child: Padding(
                  padding: const EdgeInsets.all(21),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('待回看', style: linkStyle),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                text: '${due.length}',
                                style: type(54, weight: FontWeight.w700, spacing: -1.6),
                                children: [TextSpan(text: ' 道', style: type(17))],
                              ),
                            ),
                          ),
                          if (due.isNotEmpty)
                            ActionButton(
                              '开始回看',
                              compact: true,
                              icon: Icons.play_arrow_rounded,
                              onTap: deck.openReviews,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        due.isNotEmpty
                            ? '按到期时间排列，最早到期的先看。'
                            : upcoming.isEmpty
                                ? '添加第一道错题，明天开始回看。'
                                : '下一次回看在 ${shortDate(upcoming.first.due)}。',
                        style: captionStyle,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              if (due.isNotEmpty) Heading('到期错题', trailing: Text('共 ${due.length} 道', style: captionStyle)),
            ],
          );
        }
        if (index <= due.length) return _NoteRow(deck, due[index - 1]);
        if (index == due.length + 1) {
          return Padding(
            padding: EdgeInsets.only(top: due.isEmpty ? 0 : 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (upcoming.isNotEmpty)
                  Heading('之后回看', trailing: Text('共 ${upcoming.length} 道', style: captionStyle)),
                if (upcoming.isEmpty && due.isEmpty)
                  ActionButton('新增错题', icon: Icons.add_rounded, onTap: create),
              ],
            ),
          );
        }
        return _NoteRow(deck, upcoming[index - due.length - 2]);
      },
    );
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow(this.deck, this.note);

  final Deck deck;
  final Mistake note;

  Future<void> _detail(BuildContext context) async {
    final remove = await showPanel<bool>(
      context,
      note.subject,
      Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(note.text, style: type(18, height: 1.65)),
            const SizedBox(height: 20),
            Text('回看日期  ${longDate(note.due)}', style: captionStyle),
            const SizedBox(height: 6),
            Text('间隔按 1、3、7、14 天推进，还不熟的题回到 1 天。', style: captionStyle),
            const SizedBox(height: 18),
            PlainAction('删除错题', icon: Icons.delete_outline_rounded,
                onTap: () => Navigator.pop(context, true)),
          ],
        ),
      ),
    );
    if (remove != true || !context.mounted) return;
    if (await confirm(context, '删除这道错题？', '该题的回看记录也会删除。', '删除')) {
      deck.removeNote(note);
    }
  }

  @override
  Widget build(BuildContext context) {
    final days = daysBetween(deck.today, note.due);
    final timing = days < 0
        ? '已过期 ${-days} 天'
        : days == 0 ? '今天' : shortDate(note.due);
    return Press(
      onTap: () => _detail(context),
      scale: 0.985,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 19),
          Row(
            children: [
              if (days <= 0) ...[
                const Icon(Icons.circle, size: 7, color: pine),
                const SizedBox(width: 7),
              ],
              Expanded(
                child: Text(
                  note.subject,
                  style: type(15, weight: FontWeight.w700, color: days <= 0 ? pine : ink),
                ),
              ),
              Text('$timing  ·  间隔 ${note.interval} 天', style: captionStyle),
              const Icon(Icons.chevron_right_rounded, color: quiet, size: 18),
            ],
          ),
          const SizedBox(height: 8),
          Text(note.text, style: bodyStyle, maxLines: 3, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 19),
          const Rule(),
        ],
      ),
    );
  }
}

class RecordPage extends StatelessWidget {
  const RecordPage(this.deck, this.run, {super.key});

  final Deck deck;
  final Session run;

  @override
  Widget build(BuildContext context) {
    // Keep the sheet in the stage tree so that restoring a draft doesn't
    // push a second route, and the keyboard can resize the editor.
    final safe = MediaQuery.paddingOf(context);
    return Padding(
      padding: EdgeInsets.only(top: safe.top + barHeight + 12),
      child: LayoutBuilder(
        builder: (context, bounds) => Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (bounds.maxHeight - safe.bottom > 655)
              Padding(
                padding: const EdgeInsets.only(bottom: 28),
                child: Text(
                  clockDigits(run.workedMs),
                  style: type(48, weight: FontWeight.w700, spacing: -1.5),
                  textAlign: TextAlign.center,
                ),
              ),
            Flexible(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  color: Color(0xFFFAFCFB),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                  border: Border.fromBorderSide(BorderSide(color: Colors.white)),
                  boxShadow: [
                    BoxShadow(color: Color(0x0E142B29), blurRadius: 26, offset: Offset(0, -6)),
                  ],
                ),
                child: SingleChildScrollView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(gutter, 23, gutter, safe.bottom + 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('记录错题', style: type(28, weight: FontWeight.w700)),
                      const SizedBox(height: 7),
                      Text(
                        '本轮已专注 ${focusLabel(run.workedMs)}${run.taskId == null ? '' : '，任务已完成'}。',
                        style: type(15, color: muted),
                      ),
                      const SizedBox(height: 12),
                      _NoteEditor(deck, run: run),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoteEditor extends StatefulWidget {
  const _NoteEditor(this.deck, {this.run});

  final Deck deck;
  final Session? run;

  @override
  State<_NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<_NoteEditor> {
  late String _subject;
  late final TextEditingController _text;

  @override
  void initState() {
    super.initState();
    _subject = widget.run?.noteSubject ?? '';
    _text = TextEditingController(text: widget.run?.draft ?? '');
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    FocusScope.of(context).unfocus();
    final name = await pickSubject(context, widget.deck, _subject);
    if (name == null || !mounted) return;
    setState(() => _subject = name);
    if (widget.run != null) widget.deck.updateDraft(subject: name);
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (widget.run != null) {
      widget.deck.startRest(saveNote: true);
    } else {
      widget.deck.addNote(_subject, _text.text);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inSession = widget.run != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Press(
          onTap: _pick,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                Text('科目', style: bodyStyle),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    _subject.isEmpty ? '未分类' : _subject,
                    textAlign: TextAlign.end,
                    style: type(16, color: pine, weight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.expand_more_rounded, size: 20, color: pine),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _text,
          minLines: 5,
          maxLines: 9,
          maxLength: 500,
          style: bodyStyle,
          decoration: fieldDecoration('题目、出错原因或正确解法'),
          onChanged: inSession ? (text) => widget.deck.updateDraft(text: text) : null,
        ),
        const SizedBox(height: 6),
        Text('首次回看安排在明天，之后按 1、3、7、14 天的间隔复习。', style: captionStyle),
        const SizedBox(height: 26),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _text,
          builder: (context, value, _) => ActionButton(
            inSession ? '保存并开始休息' : '保存错题',
            onTap: value.text.trim().isEmpty ? null : _submit,
          ),
        ),
        if (inSession) ...[
          const SizedBox(height: 8),
          PlainAction('跳过，直接休息', onTap: () {
            FocusScope.of(context).unfocus();
            widget.deck.startRest(saveNote: false);
          }),
        ],
      ],
    );
  }
}
