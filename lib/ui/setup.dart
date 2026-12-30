import 'package:material_ui/material_ui.dart';

import '../curriculum.dart';
import '../deck.dart';
import 'design.dart';
import 'guide.dart';

class SetupPage extends StatefulWidget {
  const SetupPage(this.deck, {super.key});
  final Deck deck;

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  String? region;
  // Keep the selection stable if a download completes during setup.
  List<Book> books = [];
  Book? first;
  final subjects = <Book>{};
  int grade = 7;
  late DateTime examDate = widget.deck.exam.date;
  late int minutes = widget.deck.exam.minutes;
  int get step => region == null
      ? 1
      : first == null
      ? 2
      : 3;

  late final hasPlan =
      widget.deck.exam.subjects.isNotEmpty || widget.deck.tasks.isNotEmpty;
  String? chosenLanguage;
  String get language =>
      chosenLanguage ??
      (widget.deck.needsSetup && !hasPlan && region != null
          ? (region == 'CN' ? 'zh' : 'en')
          : widget.deck.language);

  String tr(String en, String zh) => language == 'zh' ? zh : en;

  String credibility(Book book, {int? year}) {
    final total = year == null
        ? book.chapters.values.fold<int>(
            0,
            (sum, titles) => sum + titles.length,
          )
        : book.chapters[year]!.length;
    final checked = year == null
        ? book.verifiedCounts.values.fold<int>(0, (sum, n) => sum + n)
        : book.verifiedCounts[year] ?? 0;
    if (book.sourceLevel == 'verified' || checked == total) {
      return tr('Verified directory', '目录已核实');
    }
    if (checked > 0) {
      return tr(
        'Partly verified directory · Suggested topics',
        '部分目录已核实 · 含建议主题',
      );
    }
    if (book.sourceLevel == 'verified-outline') {
      return tr('Verified outline · Suggested topics', '大纲已核实 · 建议主题');
    }
    return tr('Suggested topics', '建议主题');
  }

  Future<void> pickDate() async {
    final today = widget.deck.today;
    final date = await showDatePicker(
      context: context,
      locale: Locale(language),
      initialDate: examDate.isBefore(today) ? today : examDate,
      firstDate: today,
      lastDate: DateTime(today.year + 100, 12, 31),
      helpText: tr('Exam date', '考试日期'),
    );
    if (mounted && date != null) setState(() => examDate = date);
  }

  String duration(int value) => tr('$value min', '$value 分钟');

  Future<void> pickMinutes() async {
    final choices = {
      15,
      30,
      45,
      60,
      75,
      90,
      120,
      150,
      180,
      240,
      minutes,
    }.toList()..sort();
    final selected = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(
          tr('Daily study time', '每日可用时间'),
          style: context.sectionStyle,
        ),
        children: [
          for (final value in choices)
            RadioMenuButton<int>(
              value: value,
              groupValue: minutes,
              onChanged: (v) => Navigator.pop(context, v),
              child: Text(duration(value)),
            ),
        ],
      ),
    );
    if (mounted && selected != null) setState(() => minutes = selected);
  }

  void back() {
    if (step == 1) {
      Navigator.pop(context);
    } else {
      setState(() {
        if (first == null) region = null;
        first = null;
        subjects.clear();
      });
    }
  }

  Future<void> finish() async {
    final deck = widget.deck;
    final pushed = !deck.needsSetup;
    if (hasPlan) {
      final ok = await confirm(
        context,
        tr('Replace your courses?', '更换课程？'),
        tr(
          'This replaces your subjects, chapters and today’s edits with the new plan. Past activity stays saved.',
          '新计划将替换科目、章节和今日编辑，保留历史进度。',
        ),
        tr('Replace', '更换'),
        cancel: tr('Cancel', '取消'),
      );
      if (!ok || !mounted) return;
    }
    deck.setup(
      region!,
      grade,
      subjects.toList(),
      locale: language,
      date: examDate,
      minutes: minutes,
    );
    if (pushed) Navigator.popUntil(context, (route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.deck.needsSetup;
    return Localizations.override(
      context: context,
      locale: Locale(language),
      child: PopScope(
        canPop: step == 1,
        onPopInvokedWithResult: (popped, _) {
          if (!popped && step > 1) back();
        },
        child: Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: Column(
                  children: [
                    _header(initial),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, bounds) {
                          final pinned = step == 3 && bounds.maxHeight >= 380;
                          return Column(
                            children: [
                              Expanded(child: _choices(pinned)),
                              if (pinned)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    gutter,
                                    8,
                                    gutter,
                                    16,
                                  ),
                                  child: _summary(context),
                                ),
                            ],
                          );
                        },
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

  Widget _header(bool initial) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
    child: Column(
      children: [
        Row(
          children: [
            if (step > 1 || !initial)
              IconButton(
                color: context.accent,
                onPressed: back,
                tooltip: tr('Back', '返回'),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'FocusDeck',
                  style: context.type(17, weight: FontWeight.w700),
                ),
              ),
            ),
            PlainAction(
              language == 'zh' ? 'English' : '中文',
              onTap: () => setState(
                () => chosenLanguage = language == 'zh' ? 'en' : 'zh',
              ),
            ),
            if (initial) ...[
              const SizedBox(width: 8),
              PlainAction(
                tr('Skip', '跳过'),
                onTap: () {
                  widget.deck.skipGuide(locale: language);
                },
              ),
            ],
          ],
        ),
        GuideSteps(step - 1, coursesOnly: !initial),
      ],
    ),
  );

  Widget _choices(bool pinned) => RepaintBoundary(
    child: ListView(
      key: ValueKey(step),
      padding: const EdgeInsets.fromLTRB(gutter, 16, gutter, 32),
      children: [
        Heading(switch (step) {
          1 => tr('Country or region', '国家或地区'),
          2 => tr('Choose a book or outline', '选择教材或大纲'),
          _ => tr(
            region == 'UK' || region == 'AU'
                ? 'Year and subjects'
                : 'Grade and subjects',
            '年级与科目',
          ),
        }, large: true),
        const SizedBox(height: 12),
        if (step == 1) ...[
          Text(
            tr(
              'Find your textbooks and build today’s plan.',
              '找到正在用的教材，生成今日计划。',
            ),
            style: context.type(15, color: context.muted),
          ),
          const SizedBox(height: 16),
          Panel(
            child: Column(
              children: [
                for (final MapEntry(key: code, value: info)
                    in regions.entries) ...[
                  if (code != regions.keys.first) const Rule(indent: 18),
                  ListTile(
                    title: Text(
                      tr(info.name, info.chineseName),
                      style: context.bodyStyle,
                    ),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      color: context.quiet,
                      size: 19,
                    ),
                    onTap: () => setState(() {
                      region = code;
                      books = widget.deck.curriculum.books[code]!;
                      grade = 7;
                    }),
                  ),
                ],
              ],
            ),
          ),
        ] else if (step == 2) ...[
          Text(
            tr(
              'Start with one subject. Add more on the next step.',
              '先点一本教材，下一步可添加更多科目。',
            ),
            style: context.type(15, color: context.muted),
          ),
          const SizedBox(height: 8),
          Text(books.first.regionSource, style: context.captionStyle),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, bounds) => Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final (i, book) in books.indexed)
                  SizedBox(
                    width: (bounds.maxWidth - 16) / 2,
                    child: Press(
                      onTap: () => setState(() {
                        first = book;
                        subjects.add(book);
                      }),
                      child: _Cover(book, i, credibility(book)),
                    ),
                  ),
              ],
            ),
          ),
        ] else ...[
          Wrap(
            spacing: 8,
            children: [
              for (final year in first!.chapters.keys)
                ChoiceChip(
                  label: Text('$year'),
                  backgroundColor: context.card,
                  selectedColor: context.tint,
                  checkmarkColor: context.accent,
                  side: BorderSide(
                    color: year == grade ? context.accent : context.line,
                  ),
                  selected: year == grade,
                  onSelected: (_) => setState(() => grade = year),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            tr(
              'We’ll add the chapters for this grade. You can edit them later.',
              '将按年级自动添加章节，之后可随时编辑。',
            ),
            style: context.captionStyle,
          ),
          const SizedBox(height: 12),
          Panel(
            child: Column(
              children: [
                for (final b in [
                  first!,
                  ...books.where((b) => b != first),
                ]) ...[
                  if (b != first) const Rule(indent: 16),
                  CheckboxListTile(
                    value: subjects.contains(b),
                    onChanged: (v) => setState(() {
                      if (v == true) {
                        subjects.add(b);
                      } else {
                        subjects.remove(b);
                      }
                    }),
                    title: Text(b.name, style: context.bodyStyle),
                    subtitle: Text(
                      '${b.edition} · ${b.chapters[grade]!.length} ${tr("chapters", "章")}\n${credibility(b, year: grade)}',
                      style: context.captionStyle,
                    ),
                  ),
                ],
              ],
            ),
          ),
          for (final b in subjects)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                '${b.name} · ${b.source}',
                style: context.captionStyle,
              ),
            ),
          if (!pinned) ...[
            const SizedBox(height: 16),
            Builder(builder: _summary),
          ],
        ],
      ],
    ),
  );

  Widget _summary(BuildContext context) {
    Widget row(String title, String value, VoidCallback onTap) => Press(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            Expanded(child: Text(title, style: context.type(14))),
            const SizedBox(width: 6),
            Text(value, style: context.linkStyle),
            Icon(Icons.chevron_right_rounded, size: 18, color: context.quiet),
          ],
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            children: [
              row(
                tr('Exam date', '考试日期'),
                context.longDate(examDate),
                pickDate,
              ),
              const Rule(indent: 12),
              row(tr('Daily time', '每日可用时间'), duration(minutes), pickMinutes),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _createAction(),
      ],
    );
  }

  Widget _createAction() {
    final count = subjects.fold<int>(
      0,
      (n, b) => n + b.chapters[grade]!.length,
    );
    return subjects.isEmpty
        ? Panel(
            padding: const EdgeInsets.all(16),
            child: Semantics(
              liveRegion: true,
              child: Text(
                tr(
                  'Select at least one subject to create a plan.',
                  '至少选择一个科目，才能生成计划。',
                ),
                style: context.bodyStyle,
              ),
            ),
          )
        : Press(
            onTap: finish,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.accent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: SizedBox(
                height: 56,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          tr('Create my plan', '生成计划'),
                          style: context.type(
                            17,
                            color: context.onAccent,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      tr('$count chapters', '$count 章'),
                      style: context.type(13, color: context.onAccent),
                    ),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 20,
                      color: context.onAccent,
                    ),
                  ],
                ),
              ),
            ),
          );
  }
}

// The muted spine colors identify books independently of the app theme.
class _Cover extends StatelessWidget {
  const _Cover(this.book, this.index, this.kind);
  final String kind;
  final Book book;
  final int index;

  @override
  Widget build(BuildContext context) {
    const colors = [
      Color(0xFF32679D),
      Color(0xFF526982),
      Color(0xFF405889),
      Color(0xFF456D91),
      Color(0xFF575F83),
    ];
    final spine = colors[index % colors.length];
    final color = context.isDark ? Color.lerp(spine, context.ink, .42)! : spine;
    return Panel(
      child: Stack(
        children: [
          Positioned(
            top: 0,
            bottom: 0,
            left: 0,
            width: 7,
            child: ColoredBox(color: color),
          ),
          Container(
            constraints: const BoxConstraints(minHeight: 174),
            padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.menu_book_outlined, color: color, size: 24),
                const SizedBox(height: 12),
                Text(
                  book.name,
                  style: context.type(18, weight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(book.edition, style: context.captionStyle),
                const SizedBox(height: 10),
                Text(kind, style: context.type(12, color: context.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
