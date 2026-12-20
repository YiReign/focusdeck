import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../widgets/glass_card.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({required this.appState, super.key});

  final AppState appState;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _minutesController;
  late DateTime _examDate;
  late List<SubjectWeight> _subjects;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.appState.examName);
    _minutesController = TextEditingController(
      text: '${widget.appState.dailyMinutes}',
    );
    _examDate = widget.appState.examDate;
    _subjects = List<SubjectWeight>.of(widget.appState.subjects);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _minutesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: <Widget>[
            Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 112, 18, 40),
                children: <Widget>[
                  const SectionLabel('考试信息'),
                  const SizedBox(height: 10),
                  GlassCard(
                    borderRadius: 18,
                    child: Column(
                      children: <Widget>[
                        TextFormField(
                          controller: _nameController,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: '考试名称',
                            prefixIcon: Icon(Icons.flag_outlined),
                          ),
                          validator: (value) => value == null ||
                                  value.trim().isEmpty
                              ? '请输入考试名称'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: _pickDate,
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: '考试日期',
                              prefixIcon: Icon(Icons.calendar_month_outlined),
                            ),
                            child: Text(
                              '${_examDate.year} 年 ${_examDate.month} 月 ${_examDate.day} 日',
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _minutesController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: '每日可用分钟',
                            prefixIcon: Icon(Icons.schedule_outlined),
                            suffixText: '分钟',
                          ),
                          validator: (value) {
                            final minutes = int.tryParse(value ?? '');
                            if (minutes == null ||
                                minutes < 15 ||
                                minutes > 600) {
                              return '请输入 15–600 分钟';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  SectionLabel(
                    '科目与权重',
                    trailing: TextButton.icon(
                      onPressed: _addSubject,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('添加科目'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppPalette.accent,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '权重越高，今日计划中出现得越频繁。范围为 1–5。',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  GlassCard(
                    padding: EdgeInsets.zero,
                    borderRadius: 18,
                    child: Column(
                      children: List<Widget>.generate(_subjects.length, (index) {
                        final subject = _subjects[index];
                        return Column(
                          children: <Widget>[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      subject.name,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: '降低权重',
                                    onPressed: subject.weight > 1
                                        ? () => _setWeight(
                                              index,
                                              subject.weight - 1,
                                            )
                                        : null,
                                    icon: const Icon(Icons.remove, size: 19),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  SizedBox(
                                    width: 30,
                                    child: Text(
                                      '${subject.weight}',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: AppPalette.accent,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: '提高权重',
                                    onPressed: subject.weight < 5
                                        ? () => _setWeight(
                                              index,
                                              subject.weight + 1,
                                            )
                                        : null,
                                    icon: const Icon(Icons.add, size: 19),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  IconButton(
                                    tooltip: '移除 ${subject.name}',
                                    onPressed: _subjects.length > 1
                                        ? () => setState(
                                              () => _subjects.removeAt(index),
                                            )
                                        : null,
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 20,
                                    ),
                                    color: AppPalette.secondary,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ],
                              ),
                            ),
                            if (index != _subjects.length - 1)
                              const HairlineDivider(indent: 16),
                          ],
                        );
                      }),
                    ),
                  ),
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: _isSaving ? null : _save,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      child: Text(_isSaving ? '正在保存…' : '保存并重新生成今日计划'),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 8,
              left: 14,
              right: 14,
              child: PageHeader(
                title: '考试设置',
                subtitle: '自定义目标、时间和科目权重',
                leading: IconButton(
                  tooltip: '返回',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back),
                  color: AppPalette.accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _examDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2045),
      helpText: '选择考试日期',
      cancelText: '取消',
      confirmText: '确定',
    );
    if (picked != null && mounted) {
      setState(() => _examDate = picked);
    }
  }

  Future<void> _addSubject() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('添加科目'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 12,
          decoration: const InputDecoration(labelText: '科目名称'),
          onSubmitted: (value) {
            if (value.trim().isNotEmpty) {
              Navigator.pop(dialogContext, value.trim());
            }
          },
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) {
                Navigator.pop(dialogContext, value);
              }
            },
            child: const Text('添加'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || !mounted) {
      return;
    }
    if (_subjects.any((subject) => subject.name == name)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('这个科目已经存在。')),
      );
      return;
    }
    setState(() => _subjects.add(SubjectWeight(name: name, weight: 3)));
  }

  void _setWeight(int index, int weight) {
    setState(() {
      _subjects[index] = SubjectWeight(
        name: _subjects[index].name,
        weight: weight,
      );
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _isSaving = true);
    await widget.appState.updateSettings(
      name: _nameController.text,
      date: _examDate,
      minutes: int.parse(_minutesController.text),
      subjectWeights: _subjects,
    );
    if (mounted) {
      Navigator.pop(context);
    }
  }
}
