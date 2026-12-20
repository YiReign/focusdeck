import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../deck.dart';
import '../scan.dart';
import '../session.dart';
import '../study.dart';
import 'design.dart';
import 'focus.dart';
import 'note_photo.dart';
import 'photo_crop.dart';

// Android can reclaim the activity while the system camera/picker is open.
Future<XFile?> _lostPhoto() async {
  if (!Platform.isAndroid) return null;
  try {
    final files = (await ImagePicker().retrieveLostData()).files;
    return files == null || files.isEmpty ? null : files.first;
  } catch (_) {
    return null;
  }
}

Future<void> restoreNotePanel(BuildContext context, Deck deck) async {
  final photo = await _lostPhoto();
  if (photo == null || !context.mounted || deck.session != null || deck.tab != 2) return;
  await showPanel<void>(context, '新增错题', _NoteEditor(deck, recovered: photo));
}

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

  Future<void> _correct(BuildContext context) async {
    var text = note.text;
    final result = await showPanel<String>(
      context,
      '编辑题目文字',
      Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              initialValue: text,
              minLines: 3,
              maxLines: 9,
              style: bodyStyle,
              decoration: fieldDecoration('补充或修正题目文字'),
              onChanged: (value) => text = value,
            ),
            const SizedBox(height: 16),
            ActionButton('保存', onTap: () => Navigator.pop(context, text)),
          ],
        ),
      ),
    );
    if (result != null && context.mounted) deck.correctText(note, result);
  }

  Future<void> _detail(BuildContext context) async {
    final remove = await showPanel<bool>(
      context,
      note.subject,
      Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (note.imagePath != null) ...[
              NotePhoto(deck.images, note.imagePath!),
              const SizedBox(height: 14),
              ListenableBuilder(
                listenable: deck,
                builder: (_, __) => Text(note.text, style: bodyStyle),
              ),
              PlainAction('编辑题目文字', icon: Icons.edit_outlined, onTap: () => _correct(context)),
            ] else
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
    final message = note.imagePath == null
        ? '该题的回看记录也会删除。'
        : '该题保存的图片和回看记录也会删除。';
    if (await confirm(context, '删除这道错题？', message, '删除') && context.mounted) {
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
          if (note.imagePath != null) ...[
            NotePhoto(deck.images, note.imagePath!, thumbnail: true),
            if (note.text.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(note.text, style: captionStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ] else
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
  const _NoteEditor(this.deck, {this.run, this.recovered});

  final Deck deck;
  final Session? run;
  final XFile? recovered;

  @override
  State<_NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<_NoteEditor> {
  late String _subject;
  late final TextEditingController _text;
  String? _imagePath;
  String? _loading;
  String? _message;
  String? _recognized;
  bool _manual = false;
  bool _submitted = false;

  bool get _active => mounted && !_submitted &&
      (widget.run == null ||
          (widget.run == widget.deck.session && widget.run!.stage == Stage.note));

  @override
  void initState() {
    super.initState();
    _subject = widget.run?.noteSubject ?? '';
    _text = TextEditingController(text: widget.run?.draft ?? '');
    _imagePath = widget.run?.draftImagePath;
    _manual = _text.text.isNotEmpty;
    if (widget.recovered != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_active) _import(recovered: widget.recovered);
      });
    } else if (widget.run != null && _imagePath == null) {
      _restorePhoto();
    }
  }

  Future<void> _restorePhoto() async {
    final photo = await _lostPhoto();
    if (_active && photo != null && _loading == null && _imagePath == null) {
      await _import(recovered: photo);
    }
  }

  @override
  void dispose() {
    // The session owns its persisted draft. A dismissed standalone panel
    // owns its unsaved copy until the user actually submits it.
    if (widget.run == null && !_submitted && _imagePath != null) {
      unawaited(widget.deck.images.delete(_imagePath!));
    }
    _text.dispose();
    super.dispose();
  }

  Future<void> _import({ImageSource? source, XFile? recovered}) async {
    if (_loading != null || !_active) return;
    final images = widget.deck.images;
    if (source != null) FocusScope.of(context).unfocus();
    setState(() {
      _loading = '正在读取图片…';
      _message = null;
    });
    XFile? photo = recovered;
    try {
      photo ??= await ImagePicker().pickImage(
        source: source!,
        imageQuality: 100,
        requestFullMetadata: false,
      );
      if (!mounted || !_active || photo == null) return;
      final path = photo.path;
      final route = MaterialPageRoute<PhotoCrop>(
        fullscreenDialog: true,
        builder: (_) => PhotoCropPage(path),
      );
      final crop = await Navigator.of(context).push(route);
      // Release the full-size preview before decoding again for a crop.
      if (crop != null && !crop.isWhole) await route.completed;
      if (!_active || crop == null) return;
      setState(() => _loading = '正在保存图片…');
      final saved = await images.importPhoto(path, crop: crop);
      if (!_active) {
        await images.delete(saved.path);
        return;
      }
      if (widget.run != null) widget.deck.setDraftImage(saved.path);
      setState(() {
        _imagePath = saved.path;
        _loading = '正在识别题目文字…';
        if (saved.cropFailed) _message = '裁剪失败，已保留原图。';
      });
      String text;
      try {
        text = await images.recognize(saved.path).timeout(const Duration(seconds: 10));
      } catch (_) {
        text = '';
      }
      if (!_active) return;
      if (text.isEmpty) {
        _message = '${_message ?? ''}未识别到文字，可直接保存图片或手动补充。';
      } else {
        _recognized = text;
        _text.text = _text.text.isEmpty ? text : '$text\n${_text.text}';
        if (widget.run != null) widget.deck.updateDraft(text: _text.text);
      }
    } catch (_) {
      if (!_active) return;
      _message = photo == null
          ? '无法打开相机或相册，请检查权限或改用手动输入。'
          : '无法保存图片，请检查存储空间后重试，也可以手动输入。';
    } finally {
      if (_active) setState(() => _loading = null);
    }
  }

  void _removeImage() {
    final path = _imagePath;
    if (path == null || _loading != null) return;
    if (_text.text == _recognized) _text.clear();
    if (widget.run != null) {
      widget.deck.setDraftImage(null);
      widget.deck.updateDraft(text: _text.text);
    } else {
      unawaited(widget.deck.images.delete(path));
    }
    setState(() {
      _imagePath = null;
      _recognized = null;
      _message = null;
      _manual = _text.text.isNotEmpty;
    });
  }

  Future<void> _pick() async {
    FocusScope.of(context).unfocus();
    final name = await pickSubject(context, widget.deck, _subject);
    if (name == null || !mounted) return;
    setState(() => _subject = name);
    if (widget.run != null) widget.deck.updateDraft(subject: name);
  }

  void _submit() {
    if (!_active || (_imagePath == null && _text.text.trim().isEmpty)) return;
    _submitted = true;
    FocusScope.of(context).unfocus();
    if (widget.run != null) {
      widget.deck.startRest(saveNote: true);
    } else {
      widget.deck.addNote(_subject, _text.text, imagePath: _imagePath);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inSession = widget.run != null;
    final path = _imagePath;
    final busy = _loading != null;
    final recognizing = busy && path != null;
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
        if (path != null) ...[
          NotePhoto(widget.deck.images, path, height: 190),
          if (!busy)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(path.contains('-original.') ? '原图' : '高清版', style: linkStyle),
                PlainAction('移除图片', icon: Icons.close_rounded, onTap: _removeImage),
              ],
            ),
        ] else if (!busy) ...[
          Row(
            children: [
              Expanded(
                child: ActionButton(
                  '拍照',
                  icon: Icons.photo_camera_outlined,
                  compact: true,
                  onTap: () => _import(source: ImageSource.camera),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ActionButton(
                  '相册选图',
                  icon: Icons.photo_library_outlined,
                  compact: true,
                  secondary: true,
                  onTap: () => _import(source: ImageSource.gallery),
                ),
              ),
            ],
          ),
          if (!_manual)
            PlainAction('手动输入', icon: Icons.edit_outlined, onTap: () => setState(() => _manual = true)),
        ],
        if (busy)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(color: pine, strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                Text(_loading!, style: linkStyle),
              ],
            ),
          ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(_message!, style: type(14, color: pine)),
          ),
        if (!busy && (_manual || path != null)) ...[
          if (path != null) Text('题目文字 · 可修改', style: captionStyle),
          const SizedBox(height: 8),
          TextField(
            controller: _text,
            minLines: path == null ? 5 : 2,
            maxLines: 9,
            style: bodyStyle,
            decoration: fieldDecoration(path == null ? '题目、出错原因或正确解法' : '可选，补充或修正题目文字'),
            onChanged: inSession ? (text) => widget.deck.updateDraft(text: text) : null,
          ),
        ],
        const SizedBox(height: 6),
        Text('首次回看安排在明天，之后按 1、3、7、14 天的间隔复习。', style: captionStyle),
        const SizedBox(height: 26),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _text,
          builder: (context, value, _) => ActionButton(
            recognizing
                ? (inSession ? '跳过识别，保存并休息' : '跳过识别，保存图片')
                : (inSession ? '保存并开始休息' : '保存错题'),
            onTap: path == null && (busy || value.text.trim().isEmpty) ? null : _submit,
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
