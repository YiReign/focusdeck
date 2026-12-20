import 'package:flutter/material.dart';

import '../curriculum.dart';
import '../deck.dart';
import 'design.dart';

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
  int get step => region == null
      ? 1
      : first == null
      ? 2
      : 3;

  String tr(String en, String zh) => region == null
      ? context.tr(en, zh)
      : region == 'CN'
      ? zh
      : en;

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
    final replacing = !deck.needsSetup;
    if (replacing) {
      final ok = await confirm(
        context,
        tr('Replace your courses?', '更换课程？'),
        tr(
          'This replaces your subjects, chapters and today’s edits. Past activity and exam settings stay saved.',
          '将替换科目、章节和今日编辑，保留历史进度与考试设置。',
        ),
        tr('Replace', '更换'),
      );
      if (!ok || !mounted) return;
    }
    deck.setup(region!, grade, subjects.toList());
    if (replacing) Navigator.popUntil(context, (route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: step == 1,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && step > 1) back();
      },
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFCCE9E0), paper, Color(0xFFF9F4E9)],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: ListView(
                  key: ValueKey(step),
                  padding: const EdgeInsets.fromLTRB(gutter, 24, gutter, 32),
                  children: [
                    Row(
                      children: [
                        if (step > 1 || !widget.deck.needsSetup)
                          IconButton(
                            onPressed: back,
                            icon: const Icon(Icons.arrow_back_rounded),
                          ),
                        Text(
                          'FocusDeck',
                          style: type(16, weight: FontWeight.w800),
                        ),
                        const Spacer(),
                        Text('$step / 3', style: linkStyle),
                      ],
                    ),
                    const SizedBox(height: 36),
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
                    const SizedBox(height: 16),
                    if (step == 1) ...[
                      Text(
                        tr(
                          'Find a study plan for your curriculum.',
                          '根据课程选择学习计划。',
                        ),
                        style: bodyStyle,
                      ),
                      const SizedBox(height: 24),
                      for (final MapEntry(key: code, value: info)
                          in regions.entries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Press(
                            onTap: () => setState(() {
                              region = code;
                              books = widget.deck.curriculum.books[code]!;
                              grade = 7;
                            }),
                            child: Glass(
                              radius: 20,
                              child: Padding(
                                padding: const EdgeInsets.all(21),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        tr(info.name, info.chineseName),
                                        style: type(
                                          18,
                                          weight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const Icon(
                                      Icons.arrow_forward_rounded,
                                      color: pine,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ] else if (step == 2) ...[
                      Text(
                        tr(
                          'Start with one subject. You can add more next.',
                          '先选一科，下一步可多选科目。',
                        ),
                        style: bodyStyle,
                      ),
                      const SizedBox(height: 8),
                      Text(books.first.regionSource, style: captionStyle),
                      const SizedBox(height: 22),
                      LayoutBuilder(
                        builder: (context, bounds) => Wrap(
                          spacing: 16,
                          runSpacing: 20,
                          children: [
                            for (final (i, book) in books.indexed)
                              SizedBox(
                                width: (bounds.maxWidth - 16) / 2,
                                child: Press(
                                  onTap: () => setState(() {
                                    first = book;
                                    subjects.add(book);
                                  }),
                                  child: _Cover(
                                    book,
                                    i,
                                    book.sourceLevel == 'framework'
                                        ? tr('Study framework', '学习框架')
                                        : tr('Curriculum outline', '课程大纲'),
                                  ),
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
                              selected: year == grade,
                              onSelected: (_) => setState(() => grade = year),
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text(
                        tr(
                          'Topics are added as editable chapters.',
                          '自动添加章节，之后可随时编辑。',
                        ),
                        style: captionStyle,
                      ),
                      const SizedBox(height: 12),
                      Glass(
                        child: Column(
                          children: [
                            for (final b in [
                              first!,
                              ...books.where((b) => b != first),
                            ])
                              CheckboxListTile(
                                value: subjects.contains(b),
                                onChanged: (v) => setState(() {
                                  if (v == true) {
                                    subjects.add(b);
                                  } else {
                                    subjects.remove(b);
                                  }
                                }),
                                title: Text(b.name, style: bodyStyle),
                                subtitle: Text(
                                  '${b.edition} · ${b.chapters[grade]!.length} ${tr("chapters", "章")}',
                                  style: captionStyle,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final b in subjects)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            '${b.name} · ${b.source}',
                            style: captionStyle,
                          ),
                        ),
                      const SizedBox(height: 16),
                      ActionButton(
                        tr('Create my plan', '生成计划'),
                        onTap: subjects.isEmpty ? null : finish,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Original typographic covers with a recessed spine and fine contour lines.
class _Cover extends StatelessWidget {
  const _Cover(this.book, this.index, this.kind);
  final String kind;
  final Book book;
  final int index;

  @override
  Widget build(BuildContext context) {
    const colors = [
      Color(0xFF12675F),
      Color(0xFFB14C36),
      Color(0xFF385584),
      Color(0xFF87652E),
      Color(0xFF684665),
    ];
    final color = colors[index % colors.length];
    return Container(
      constraints: const BoxConstraints(minHeight: 183),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.horizontal(
          left: Radius.circular(5),
          right: Radius.circular(13),
        ),
        gradient: LinearGradient(
          colors: [
            color,
            Color.lerp(color, Colors.white, .19)!,
            Color.lerp(color, Colors.black, .24)!,
            color,
            color,
          ],
          stops: const [0, .04, .07, .09, 1],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x30132F2A),
            offset: Offset(1, 6),
            blurRadius: 9,
          ),
        ],
      ),
      child: Stack(
        children: [
          for (var i = 0; i < 6; i++)
            Positioned(
              right: -26.0 + i * 6,
              bottom: -52.0 + i * 6,
              child: Container(
                width: 135.0 - i * 12,
                height: 135.0 - i * 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white38),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(19, 22, 9, 75),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  book.name,
                  style: type(19, color: Colors.white, weight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(book.edition, style: type(12, color: Colors.white)),
                const SizedBox(height: 12),
                Text(kind, style: type(12, color: Colors.white)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
