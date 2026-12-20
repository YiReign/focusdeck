import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../deck.dart';
import '../study.dart';
import 'design.dart';

void openSettings(BuildContext context, Deck deck) {
  Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (context) => Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: gutter, vertical: 5),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: PlainAction(
                      '返回',
                      icon: Icons.arrow_back_ios_new_rounded,
                      onTap: () => Navigator.pop(context),
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(gutter, 16, gutter, 24),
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
  ));
}

class SettingsPage extends StatelessWidget {
  const SettingsPage(this.deck, {super.key});

  final Deck deck;

  void _subject(BuildContext context, [Subject? subject]) {
    showPanel<void>(
      context,
      subject == null ? '添加科目' : '编辑科目',
      _FieldEditor(
        initial: subject?.name ?? '',
        hint: '科目名称',
        weight: subject?.weight ?? 3,
        remove: subject == null ? null : () => deck.deleteSubject(subject),
        save: (name, weight) {
          final exists = deck.exam.subjects.any((s) => s != subject && s.name == name);
          if (exists) return '已有同名科目';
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
        const Heading('设置', large: true),
        if (deck.saveFailed)
          PlainAction('保存失败，点此重试', onTap: deck.retrySave),
        const SizedBox(height: 30),
        const Heading('考试安排'),
        const SizedBox(height: 13),
        DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 17),
            child: Column(
              children: [
                _SettingRow(
                  '考试名称',
                  exam.name,
                  onTap: () => showPanel<void>(
                    context,
                    '考试名称',
                    _FieldEditor(
                      initial: exam.name,
                      hint: '输入考试名称',
                      save: (value, _) {
                        deck.setExam(name: value);
                        return null;
                      },
                    ),
                  ),
                ),
                const Rule(),
                _SettingRow(
                  '考试日期',
                  longDate(exam.date),
                  onTap: () => showPanel<void>(context, '考试日期', _DateEditor(deck)),
                ),
                const Rule(),
                _SettingRow(
                  '每日可用',
                  '${exam.minutes} 分钟',
                  onTap: () => showPanel<void>(
                    context,
                    '每日可用时间',
                    _FieldEditor(
                      initial: '${exam.minutes}',
                      hint: '1 到 1440',
                      minutes: true,
                      save: (value, _) {
                        final minutes = int.tryParse(value);
                        if (minutes == null || minutes < 1 || minutes > 1440) {
                          return '请输入 1 到 1440 之间的整数';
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
        ),
        const SizedBox(height: 28),
        Heading(
          '科目与权重',
          trailing: PlainAction('添加科目', icon: Icons.add_rounded, onTap: () => _subject(context)),
        ),
        const SizedBox(height: 5),
        Text('权重从 1 到 5，数字越大，分配的时间越多。点科目名称可修改或删除。', style: captionStyle),
        const SizedBox(height: 12),
        if (exam.subjects.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text('还没有科目，仍可使用自由专注。', style: bodyStyle),
          ),
        for (final subject in exam.subjects) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Press(
                    onTap: () => _subject(context, subject),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 46),
                      child: Row(
                        children: [
                          Flexible(child: Text(subject.name, style: type(17, weight: FontWeight.w600))),
                          const SizedBox(width: 5),
                          const Icon(Icons.chevron_right_rounded, color: quiet, size: 18),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _Weight(
                  value: subject.weight,
                  change: (w) => deck.putSubject(subject.name, w, replace: subject),
                ),
              ],
            ),
          ),
          const Rule(),
        ],
        const SizedBox(height: 20),
        Text('更改后会自动更新今日计划，已记录的专注时间和错题会保留。', style: captionStyle),
      ],
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow(this.title, this.value, {required this.onTap});

  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Press(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 19),
        child: Row(
          children: [
            Text(title, style: type(16, weight: FontWeight.w600)),
            const SizedBox(width: 18),
            Expanded(child: Text(value, style: type(15, color: muted), textAlign: TextAlign.end)),
            const SizedBox(width: 5),
            const Icon(Icons.chevron_right_rounded, size: 19, color: quiet),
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
        label: delta > 0 ? '增加权重' : '降低权重',
        onTap: next >= 1 && next <= 5 ? () => change(next) : null,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(delta > 0 ? Icons.add_rounded : Icons.remove_rounded, size: 18, color: pine),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.77),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          step(-1),
          SizedBox(
            width: 29,
            child: Text('$value', style: type(17, weight: FontWeight.w700), textAlign: TextAlign.center),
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
    _controller.selection = TextSelection(baseOffset: 0, extentOffset: widget.initial.length);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final value = _controller.text.trim();
    final error = value.isEmpty ? '内容不能为空' : widget.save(value, _weight);
    if (error != null) {
      setState(() => _error = error);
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _delete() async {
    final yes = await confirm(context, '删除${widget.initial}？', '该科目的错题和专注记录会保留。', '删除');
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
          style: bodyStyle,
          maxLength: widget.minutes ? 4 : (widget.weight == null ? 30 : 14),
          keyboardType: widget.minutes ? TextInputType.number : TextInputType.text,
          inputFormatters: widget.minutes ? [FilteringTextInputFormatter.digitsOnly] : null,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
          decoration: fieldDecoration(widget.hint,
              error: _error, suffix: widget.minutes ? '分钟' : null),
        ),
        if (widget.weight != null) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('权重', style: bodyStyle),
              _Weight(value: _weight, change: (w) => setState(() => _weight = w)),
            ],
          ),
        ],
        const SizedBox(height: 22),
        ActionButton('保存', onTap: _save),
        if (widget.remove != null) ...[
          const SizedBox(height: 8),
          PlainAction('删除科目', icon: Icons.delete_outline_rounded, onTap: _delete),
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
      flex: suffix == '年' ? 4 : 3,
      child: CupertinoPicker(
        scrollController: controller,
        itemExtent: 44,
        onSelectedItemChanged: (index) => change(index + offset),
        children: [
          for (var i = 0; i < count; i++)
            Center(child: Text('${i + offset}$suffix', style: type(19, weight: FontWeight.w600))),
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
              _wheel(_years, 101, _firstYear, '年', (v) => _update(year: v)),
              _wheel(_months, 12, 1, '月', (v) => _update(month: v)),
              _wheel(_days, _length, 1, '日', (v) => _update(day: v)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          invalid ? '请选择今天或之后的日期' : '${longDate(selected)}  ${weekDay(selected)}',
          style: captionStyle,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 18),
        ActionButton(
          '保存日期',
          onTap: invalid ? null : () {
            widget.deck.setExam(date: selected);
            Navigator.pop(context);
          },
        ),
      ],
    );
  }
}
