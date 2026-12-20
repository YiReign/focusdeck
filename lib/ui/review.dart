import 'package:flutter/material.dart';

import '../deck.dart';
import '../session.dart';
import 'design.dart';
import 'note_photo.dart';

class ReviewPage extends StatelessWidget {
  const ReviewPage(this.deck, this.run, {super.key});

  final Deck deck;
  final Session run;

  @override
  Widget build(BuildContext context) {
    if (run.queue.isEmpty) return const SizedBox.shrink();
    final note = deck.notes.firstWhere((m) => m.id == run.queue.first);
    final processed = run.skipped + run.reviewed;
    final total = processed + run.queue.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Heading(
              '回看错题',
              large: true,
              trailing: Text('${processed + 1} / $total', style: type(17, color: muted)),
            ),
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: processed / total,
                backgroundColor: line,
                color: pine,
              ),
            ),
            const SizedBox(height: 28),
          ],
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 240),
          child: Glass(
            key: ValueKey(note.id),
            child: Container(
              padding: const EdgeInsets.all(24),
              constraints: const BoxConstraints(minHeight: 238),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(note.subject, style: type(17, color: pine, weight: FontWeight.w700))),
                      Text('当前间隔 ${note.interval} 天', style: captionStyle),
                    ],
                  ),
                  const SizedBox(height: 22),
                  if (note.imagePath != null) ...[
                    NotePhoto(
                      deck.images,
                      note.imagePath!,
                      height: (MediaQuery.sizeOf(context).height * 0.4).clamp(220.0, 380.0).toDouble(),
                    ),
                    if (note.text.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Press(
                        label: '查看完整题目文字',
                        onTap: () => showPanel<void>(
                          context,
                          '题目文字',
                          SelectableText(note.text, style: bodyStyle),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                note.text,
                                style: type(15, height: 1.55, color: muted),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded, color: quiet, size: 18),
                          ],
                        ),
                      ),
                    ],
                  ] else
                    Text(note.text, style: type(20, height: 1.65, weight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 26),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ActionButton(
                        '还不熟',
                        secondary: true,
                        onTap: () => deck.answer(remembered: false),
                      ),
                      const SizedBox(height: 9),
                      Text('明天再看', style: captionStyle, textAlign: TextAlign.center),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ActionButton('记住了', onTap: () => deck.answer(remembered: true)),
                      const SizedBox(height: 9),
                      Text('${note.nextInterval} 天后回看', style: captionStyle, textAlign: TextAlign.center),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                PlainAction('跳过这道', onTap: () => deck.answer()),
                if (run.queue.length > 1)
                  PlainAction('跳过剩余，查看汇总', onTap: deck.skipReviews),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class SummaryPage extends StatelessWidget {
  const SummaryPage(this.deck, this.run, {super.key});

  final Deck deck;
  final Session run;

  @override
  Widget build(BuildContext context) {
    final standalone = run.reviewOnly;
    final returnToNotes = standalone && deck.tab == 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(standalone ? '回看汇总' : '本轮完成', style: titleStyle),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: Column(
            children: [
              const Icon(Icons.check_circle_outline_rounded, size: 52, color: pine),
              const SizedBox(height: 12),
              Text(
                standalone ? '${run.reviewed} 道' : clockDigits(run.workedMs),
                style: type(56, weight: FontWeight.w700, spacing: -1.5),
              ),
              Text(standalone ? '已回看错题' : '实际专注时长', style: captionStyle),
            ],
          ),
        ),
        Column(
          children: [
            if (!standalone) ...[
              _Metric(
                run.taskId != null ? '已完成任务' : '自由专注',
                run.taskId != null
                    ? '${run.subject} · ${run.topic}'
                    : (run.subject.isEmpty ? '未选科目' : run.subject),
              ),
              _Metric('新增错题', run.added ? '1 道' : '0 道'),
            ],
            if (run.reviewed + run.skipped == 0)
              const _Metric('错题回看', '没有到期错题')
            else ...[
              _Metric('记住了', '${run.remembered} 道'),
              _Metric('还不熟', '${run.again} 道'),
              if (run.skipped > 0) _Metric('跳过，仍待回看', '${run.skipped} 道'),
            ],
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 30),
          child: ActionButton(
            returnToNotes ? '返回错题页' : '返回今日',
            icon: returnToNotes ? Icons.menu_book_rounded : Icons.today_outlined,
            onTap: deck.leave,
          ),
        ),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 17),
          child: Row(
            children: [
              Text(label, style: type(15, color: muted)),
              const SizedBox(width: 20),
              Expanded(
                child: Text(value, style: type(16, weight: FontWeight.w600), textAlign: TextAlign.end),
              ),
            ],
          ),
        ),
        const Rule(),
      ],
    );
  }
}
