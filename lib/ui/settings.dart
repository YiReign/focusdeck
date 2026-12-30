import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPicker, CupertinoPickerDefaultSelectionOverlay;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../curriculum.dart';
import '../deck.dart';
import 'editors.dart';
import 'setup.dart';
import '../study.dart';
import 'design.dart';

void openSettings(BuildContext context, Deck deck) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: gutter,
                      vertical: 5,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: PlainAction(
                        context.tr('Back', '返回'),
                        icon: Icons.arrow_back_ios_new_rounded,
                        onTap: () => Navigator.pop(context),
                      ),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(
                        gutter,
                        16,
                        gutter,
                        24,
                      ),
                      child: ListenableBuilder(
                        listenable: deck,
                        builder: (_, __) => SettingsPage(deck),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class SettingsPage extends StatelessWidget {
  const SettingsPage(this.deck, {super.key});

  final Deck deck;

  void _subject(BuildContext context, [Subject? subject]) {
    showPanel<void>(
      context,
      subject == null
          ? context.tr('Add subject', '添加科目')
          : context.tr('Edit subject', '编辑科目'),
      _FieldEditor(
        initial: subject?.name ?? '',
        hint: context.tr('Subject name', '科目名称'),
        weight: subject?.weight ?? 3,
        remove: subject == null ? null : () => deck.deleteSubject(subject),
        save: (name, weight) {
          final exists = deck.exam.subjects.any(
            (s) => s != subject && s.name == name,
          );
          if (exists) {
            return context.tr('This subject already exists', '已有同名科目');
          }
          deck.putSubject(name, weight, replace: subject);
          return null;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final exam = deck.exam;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Heading(context.tr('Settings', '设置'), large: true),
        const SizedBox(height: 16),
        _ThemePicker(deck),
        const SizedBox(height: 16),
        Panel(
          child: Column(
            children: [
              _SettingRow(
                Icons.language_rounded,
                context.tr('Language', '语言'),
                deck.language == 'zh' ? '中文' : 'English',
                onTap: () =>
                    deck.setLanguage(deck.language == 'zh' ? 'en' : 'zh'),
              ),
              const Rule(indent: 48),
              _SettingRow(
                Icons.school_outlined,
                context.tr('Courses', '课程'),
                '${deck.region} · ${deck.grade}',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => SetupPage(deck)),
                ),
              ),
              const Rule(indent: 48),
              _SettingRow(
                Icons.menu_book_outlined,
                context.tr('Chapters', '章节'),
                context.tr('Manage', '管理'),
                onTap: () => openChapters(context, deck),
              ),
              const Rule(indent: 48),
              _SettingRow(
                Icons.replay_rounded,
                context.tr('Replay guide', '重新查看引导'),
                '',
                onTap: () {
                  Navigator.popUntil(context, (route) => route.isFirst);
                  deck.replayGuide();
                },
              ),
              const Rule(indent: 48),
              _SyncSettings(deck.curriculum),
              const Rule(indent: 48),
              SwitchListTile.adaptive(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                minLeadingWidth: 20,
                horizontalTitleGap: 12,
                secondary: Icon(
                  Icons.layers_outlined,
                  size: 20,
                  color: context.muted,
                ),
                title: Text(
                  context.tr('Transparent controls', '透明控件'),
                  style: context.bodyStyle,
                ),
                activeTrackColor: context.accent,
                inactiveTrackColor: context.track,
                value: deck.transparent,
                onChanged: deck.setTransparent,
              ),
            ],
          ),
        ),
        if (deck.saveFailed)
          PlainAction(
            context.tr('Save failed. Tap to retry', '保存失败，点此重试'),
            onTap: deck.retrySave,
          ),
        const SizedBox(height: 24),
        Heading(context.tr('Exam', '考试安排')),
        const SizedBox(height: 12),
        Panel(
          child: Column(
            children: [
              _SettingRow(
                Icons.edit_outlined,
                context.tr('Exam name', '考试名称'),
                exam.name,
                onTap: () => showPanel<void>(
                  context,
                  context.tr('Exam name', '考试名称'),
                  _FieldEditor(
                    initial: exam.name,
                    hint: context.tr('Enter an exam name', '输入考试名称'),
                    save: (value, _) {
                      deck.setExam(name: value);
                      return null;
                    },
                  ),
                ),
              ),
              const Rule(indent: 48),
              _SettingRow(
                Icons.calendar_today_outlined,
                context.tr('Exam date', '考试日期'),
                context.longDate(exam.date),
                onTap: () => showPanel<void>(
                  context,
                  context.tr('Exam date', '考试日期'),
                  _DateEditor(deck),
                ),
              ),
              const Rule(indent: 48),
              _SettingRow(
                Icons.timer_outlined,
                context.tr('Daily time', '每日可用'),
                context.tr('${exam.minutes} min', '${exam.minutes} 分钟'),
                onTap: () => showPanel<void>(
                  context,
                  context.tr('Daily study time', '每日可用时间'),
                  _FieldEditor(
                    initial: '${exam.minutes}',
                    hint: context.tr('1 to 1440', '1 到 1440'),
                    minutes: true,
                    save: (value, _) {
                      final minutes = int.tryParse(value);
                      if (minutes == null || minutes < 1 || minutes > 1440) {
                        return context.tr(
                          'Enter a whole number from 1 to 1440',
                          '请输入 1 到 1440 之间的整数',
                        );
                      }
                      deck.setExam(minutes: minutes);
                      return null;
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Heading(
          context.tr('Subjects', '科目与权重'),
          trailing: PlainAction(
            context.tr('Add subject', '添加科目'),
            icon: Icons.add_rounded,
            onTap: () => _subject(context),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          context.tr(
            'Higher weights (1–5) get more time. Tap a name to edit or remove it.',
            '权重从 1 到 5，数字越大，分配的时间越多。点科目名称可修改或删除。',
          ),
          style: context.captionStyle,
        ),
        const SizedBox(height: 12),
        if (exam.subjects.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(
              context.tr(
                'No subjects yet. You can still use free focus.',
                '还没有科目，仍可使用自由专注。',
              ),
              style: context.bodyStyle,
            ),
          ),
        if (exam.subjects.isNotEmpty)
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                for (final subject in exam.subjects) ...[
                  if (subject != exam.subjects.first) const Rule(),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Press(
                            onTap: () => _subject(context, subject),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 46),
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      subject.name,
                                      style: context.bodyStyle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: context.quiet,
                                    size: 18,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        _Weight(
                          value: subject.weight,
                          change: (w) => deck.putSubject(
                            subject.name,
                            w,
                            replace: subject,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 12),
        Text(
          context.tr(
            'Changes update the automatic plan. Your edited tasks and recorded time stay saved.',
            '更改后会自动更新今日计划，已记录的专注时间会保留。',
          ),
          style: context.captionStyle,
        ),
      ],
    );
  }
}

class _ThemePicker extends StatelessWidget {
  const _ThemePicker(this.deck);

  final Deck deck;

  @override
  Widget build(BuildContext context) {
    String accentLabel(AccentColor color) => switch (color) {
      AccentColor.blue => context.tr('Blue', '蓝色'),
      AccentColor.red => context.tr('Red', '红色'),
      AccentColor.green => context.tr('Green', '绿色'),
      AccentColor.orange => context.tr('Orange', '橙色'),
      AccentColor.purple => context.tr('Purple', '紫色'),
      AccentColor.pink => context.tr('Pink', '粉色'),
    };

    String backgroundLabel(BackgroundColor color) => switch (color) {
      BackgroundColor.white => context.tr('White', '纯白'),
      BackgroundColor.lightGray => context.tr('Light gray', '浅灰'),
      BackgroundColor.blueGray => context.tr('Blue gray', '浅蓝灰'),
      BackgroundColor.beige => context.tr('Beige', '浅米色'),
      BackgroundColor.pinkGray => context.tr('Pink gray', '浅粉灰'),
      BackgroundColor.greenGray => context.tr('Green gray', '浅绿灰'),
    };

    Widget swatch(
      Color color,
      String name,
      bool selected,
      VoidCallback onTap, {
      bool outlined = false,
    }) {
      return Expanded(
        child: Press(
          label: name,
          selected: selected,
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? context.accent : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                    border: outlined ? Border.all(color: context.line) : null,
                  ),
                  child: selected
                      ? Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: foregroundOn(color),
                        )
                      : null,
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget heading(IconData icon, String title, String value) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: context.muted),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: context.bodyStyle)),
          Text(value, style: context.captionStyle),
        ],
      ),
    );

    return Panel(
      padding: const EdgeInsets.fromLTRB(6, 14, 6, 10),
      child: Column(
        children: [
          heading(
            Icons.palette_outlined,
            context.tr('Theme color', '主题色'),
            accentLabel(deck.accent),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final color in AccentColor.values)
                swatch(
                  Color(color.argb),
                  accentLabel(color),
                  deck.accent == color,
                  () => deck.setAccent(color),
                ),
            ],
          ),
          const SizedBox(height: 10),
          const Rule(indent: 10),
          const SizedBox(height: 14),
          heading(
            Icons.format_color_fill_outlined,
            context.tr('Background', '背景'),
            backgroundLabel(deck.background),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final color in BackgroundColor.values)
                swatch(
                  Color(color.argb),
                  backgroundLabel(color),
                  deck.background == color,
                  () => deck.setBackground(color),
                  outlined: true,
                ),
            ],
          ),
          if (context.isDark)
            Text(
              context.tr('Applies in light mode', '切回浅色模式后生效'),
              style: context.captionStyle,
            ),
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow(this.icon, this.title, this.value, {required this.onTap});

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Press(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: context.muted),
            const SizedBox(width: 12),
            Expanded(child: Text(title, style: context.bodyStyle)),
            if (value.isNotEmpty) ...[
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  value,
                  style: context.type(14, color: context.muted),
                  textAlign: TextAlign.end,
                ),
              ),
            ],
            const SizedBox(width: 5),
            Icon(Icons.chevron_right_rounded, size: 19, color: context.quiet),
          ],
        ),
      ),
    );
  }
}

class _Weight extends StatelessWidget {
  const _Weight({required this.value, required this.change});

  final int value;
  final ValueChanged<int> change;

  @override
  Widget build(BuildContext context) {
    Widget step(int delta) {
      final next = value + delta;
      return Press(
        label: delta > 0
            ? context.tr('Increase weight', '增加权重')
            : context.tr('Decrease weight', '降低权重'),
        onTap: next >= 1 && next <= 5 ? () => change(next) : null,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(
            delta > 0 ? Icons.add_rounded : Icons.remove_rounded,
            size: 18,
            color: context.accent,
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.paper,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          step(-1),
          SizedBox(
            width: 29,
            child: Text(
              '$value',
              style: context.type(17, weight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
          ),
          step(1),
        ],
      ),
    );
  }
}

class _FieldEditor extends StatefulWidget {
  const _FieldEditor({
    required this.initial,
    required this.hint,
    required this.save,
    this.minutes = false,
    this.weight,
    this.remove,
  });

  final String initial;
  final String hint;
  final String? Function(String, int) save;
  final bool minutes;
  final int? weight;
  final VoidCallback? remove;

  @override
  State<_FieldEditor> createState() => _FieldEditorState();
}

class _FieldEditorState extends State<_FieldEditor> {
  late final TextEditingController _controller;
  late int _weight;
  String? _error;

  @override
  void initState() {
    super.initState();
    _weight = widget.weight ?? 3;
    _controller = TextEditingController(text: widget.initial);
    _controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initial.length,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final value = _controller.text.trim();
    final error = value.isEmpty
        ? context.tr('Enter a value', '内容不能为空')
        : widget.save(value, _weight);
    if (error != null) {
      setState(() => _error = error);
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _delete() async {
    final yes = await confirm(
      context,
      context.tr('Delete ${widget.initial}?', '删除${widget.initial}？'),
      context.tr('Your focus time will stay saved.', '该科目的专注记录会保留。'),
      context.tr('Delete', '删除'),
    );
    if (!mounted || !yes) return;
    widget.remove?.call();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          autofocus: true,
          style: context.bodyStyle,
          maxLength: widget.minutes ? 4 : (widget.weight == null ? 30 : 14),
          keyboardType: widget.minutes
              ? TextInputType.number
              : TextInputType.text,
          inputFormatters: widget.minutes
              ? [FilteringTextInputFormatter.digitsOnly]
              : null,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
          decoration: fieldDecoration(
            context,
            widget.hint,
            error: _error,
            suffix: widget.minutes ? context.tr('min', '分钟') : null,
          ),
        ),
        if (widget.weight != null) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(context.tr('Weight', '权重'), style: context.bodyStyle),
              _Weight(
                value: _weight,
                change: (w) => setState(() => _weight = w),
              ),
            ],
          ),
        ],
        const SizedBox(height: 22),
        ActionButton(context.tr('Save', '保存'), onTap: _save),
        if (widget.remove != null) ...[
          const SizedBox(height: 8),
          PlainAction(
            context.tr('Delete subject', '删除科目'),
            icon: Icons.delete_outline_rounded,
            onTap: _delete,
          ),
        ],
      ],
    );
  }
}

class _DateEditor extends StatefulWidget {
  const _DateEditor(this.deck);

  final Deck deck;

  @override
  State<_DateEditor> createState() => _DateEditorState();
}

class _DateEditorState extends State<_DateEditor> {
  late final int _firstYear;
  late int _year;
  late int _month;
  late int _day;
  late final FixedExtentScrollController _years;
  late final FixedExtentScrollController _months;
  late final FixedExtentScrollController _days;

  @override
  void initState() {
    super.initState();
    final today = widget.deck.today;
    final exam = widget.deck.exam.date;
    final date = exam.isBefore(today) ? today : exam;
    _firstYear = today.year;
    _year = date.year;
    _month = date.month;
    _day = date.day;
    _years = FixedExtentScrollController(initialItem: _year - _firstYear);
    _months = FixedExtentScrollController(initialItem: _month - 1);
    _days = FixedExtentScrollController(initialItem: _day - 1);
  }

  @override
  void dispose() {
    _years.dispose();
    _months.dispose();
    _days.dispose();
    super.dispose();
  }

  int get _length => DateTime(_year, _month + 1, 0).day;

  void _update({int? year, int? month, int? day}) {
    setState(() {
      _year = year ?? _year;
      _month = month ?? _month;
      _day = math.min(day ?? _day, _length);
    });
    if (day == null && _days.hasClients && _days.selectedItem != _day - 1) {
      _days.jumpToItem(_day - 1);
    }
  }

  Widget _wheel(
    FixedExtentScrollController controller,
    int count,
    int offset,
    String suffix,
    ValueChanged<int> change,
  ) {
    return Expanded(
      flex: controller == _years ? 4 : 3,
      child: CupertinoPicker(
        scrollController: controller,
        selectionOverlay: CupertinoPickerDefaultSelectionOverlay(
          background: context.accent.withValues(alpha: .10),
        ),
        itemExtent: 44,
        onSelectedItemChanged: (index) => change(index + offset),
        children: [
          for (var i = 0; i < count; i++)
            Center(
              child: Text(
                '${i + offset}$suffix',
                style: context.type(19, weight: FontWeight.w600),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = DateTime(_year, _month, _day);
    final invalid = selected.isBefore(widget.deck.today);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 210,
          child: Row(
            children: [
              _wheel(
                _years,
                101,
                _firstYear,
                context.tr(' yr', '年'),
                (v) => _update(year: v),
              ),
              _wheel(
                _months,
                12,
                1,
                context.tr(' mo', '月'),
                (v) => _update(month: v),
              ),
              _wheel(
                _days,
                _length,
                1,
                context.tr(' d', '日'),
                (v) => _update(day: v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          invalid
              ? context.tr('Choose today or a future date', '请选择今天或之后的日期')
              : '${context.longDate(selected)}  ${context.weekDay(selected)}',
          style: context.captionStyle,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 18),
        ActionButton(
          context.tr('Save date', '保存日期'),
          onTap: invalid
              ? null
              : () {
                  widget.deck.setExam(date: selected);
                  Navigator.pop(context);
                },
        ),
      ],
    );
  }
}

class _SyncSettings extends StatelessWidget {
  const _SyncSettings(this.curriculum);
  final Curriculum curriculum;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: curriculum,
    builder: (context, _) {
      final status = switch (curriculum.status) {
        CatalogStatus.bundled => context.tr('Built in', '内置'),
        CatalogStatus.fetching => context.tr('Updating…', '更新中…'),
        CatalogStatus.cached => context.tr('Cached', '已缓存'),
        CatalogStatus.updated => context.tr('Updated', '已更新'),
        CatalogStatus.offline =>
          identical(curriculum.books, curriculum.bundled)
              ? context.tr('Offline · built in', '离线 · 内置')
              : context.tr('Offline · cached', '离线 · 缓存'),
      };
      return _SettingRow(
        Icons.link_rounded,
        context.tr('Curriculum URL', '课程网址'),
        status,
        onTap: () => _edit(context),
      );
    },
  );

  void _edit(BuildContext context) {
    var value = curriculum.url;
    String? error;
    var busy = false;
    showPanel<void>(
      context,
      context.tr('Curriculum URL', '课程网址'),
      StatefulBuilder(
        builder: (context, update) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr(
                  'Enter a direct HTTPS link to update the book list at startup. Leave blank to use built-in books. Choose courses again to apply new chapters.',
                  '输入 HTTPS 直链，启动时更新书目。留空使用内置书目。重新选择课程可应用新章节。',
                ),
                style: context.captionStyle,
              ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: value,
                keyboardType: TextInputType.url,
                autocorrect: false,
                onChanged: (v) => value = v.trim(),
                decoration: fieldDecoration(
                  context,
                  'https://…/focusdeck-curriculum.json',
                  error: error,
                ),
              ),
              const SizedBox(height: 18),
              ActionButton(
                context.tr('Save', '保存'),
                onTap: busy
                    ? null
                    : () async {
                        if (value.isNotEmpty && !validUrl(value)) {
                          update(
                            () => error = context.tr(
                              'Enter a valid HTTPS address',
                              '请输入有效的 HTTPS 网址',
                            ),
                          );
                          return;
                        }
                        update(() => busy = true);
                        final ok = await curriculum.configure(value);
                        if (!context.mounted) return;
                        if (ok) {
                          Navigator.pop(context);
                        } else {
                          update(() {
                            busy = false;
                            error = context.tr(
                              'Could not save the URL. Try again.',
                              '网址保存失败，请重试。',
                            );
                          });
                        }
                      },
              ),
            ],
          );
        },
      ),
    );
  }
}
