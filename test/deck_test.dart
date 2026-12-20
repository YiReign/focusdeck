import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:focusdeck/deck.dart';
import 'package:focusdeck/session.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'study_test.dart' as pure;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('计划、间隔、打卡和计时遵循纯 Dart 规则', pure.main);

  late DateTime time;
  late SharedPreferences prefs;
  late Deck deck;

  group('本地复习流程', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      time = DateTime(2026, 12, 20, 10);
      deck = Deck(prefs, clock: () => time);
    });

    tearDown(() => deck.dispose());

    Future<void> reopen() async {
      await Future<void>.delayed(Duration.zero);
      deck.dispose();
      await prefs.reload();
      deck = Deck(prefs, clock: () => time);
    }

    test('旧设置标签回到今日，纯文字数据仍可回看', () async {
      const key = 'focusdeck.study.v1';
      await Future<void>.delayed(Duration.zero);
      final saved = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
      saved['tab'] = 4;
      await prefs.setString(key, jsonEncode(saved));
      await reopen();
      expect(deck.tab, 0);
      expect(deck.notes.every((note) => note.imagePath == null), isTrue);
      deck.openReviews();
      expect(deck.session!.queue, hasLength(2));
    });

    test('图片草稿重启后保留科目，无文字也能保存，修正文字不重置间隔', () async {
      const path = 'mistakes/123.jpg';
      final task = deck.tasks.first;
      deck.start(task: task);
      deck.finishFocus();
      deck.setDraftImage(path);
      await reopen();
      expect(deck.session!.draftImagePath, path);
      deck.startRest(saveNote: true);
      expect(deck.session!.draftImagePath, isNull);
      expect(deck.notes.first.subject, task.subject);
      expect(deck.notes.first.text, isEmpty);
      expect(deck.notes.first.isDue(deck.today), isFalse);
      deck.leave();
      time = time.add(const Duration(days: 1));
      await reopen();
      final note = deck.notes.first;
      expect(note.imagePath, path);
      deck.openReviews();
      while (deck.session!.queue.first != note.id) {
        deck.answer();
      }
      deck.answer(remembered: true);
      deck.leave();
      deck.correctText(note, '  求 x 的值  ');
      await reopen();
      expect(deck.notes.first.text, '求 x 的值');
      expect(deck.notes.first.interval, 3);
      expect(deck.notes.first.imagePath, path);
    });

    test('绑定任务，重启后结算，休息，复习，汇总，返回今日', () async {
      final task = deck.tasks.first;
      deck.start(task: task);
      time = time.add(Duration(minutes: task.minutes + 8));
      await reopen();
      expect(deck.session!.stage, Stage.note);
      expect(deck.session!.noteSubject, task.subject);
      expect(deck.isDone(task), isTrue);
      expect(deck.focusMs, task.minutes * 60000);

      deck.updateDraft(text: '检查单位');
      await reopen();
      expect(deck.session!.draft, '检查单位');
      deck.startRest(saveNote: true);
      expect(deck.notes.first.text, '检查单位');
      expect(deck.session!.stage, Stage.rest);
      time = time.add(const Duration(minutes: 5));
      deck.refresh();
      expect(deck.session!.stage, Stage.review);
      expect(deck.session!.queue, hasLength(2));
      deck.answer(remembered: true);
      await reopen();
      expect(deck.session!.queue, hasLength(1));
      deck.answer(remembered: false);
      expect(deck.dueNotes, isEmpty);
      expect(deck.session!.stage, Stage.summary);
      deck.leave();
      expect(deck.tab, 0);
      expect(deck.completed, 1);
      expect(deck.focusMs, task.minutes * 60000);
    });

    test('空科目可自由专注，暂停、重启、继续和退出只统计实际时长', () async {
      for (final subject in [...deck.exam.subjects]) {
        deck.deleteSubject(subject);
      }
      deck.go(1);
      deck.chooseMinutes(15);
      deck.start();
      expect(deck.session!.subject, isEmpty);
      time = time.add(const Duration(seconds: 70));
      deck.togglePause();
      time = time.add(const Duration(hours: 1));
      await reopen();
      expect(deck.session!.sinceMs, isNull);
      deck.togglePause();
      time = time.add(const Duration(seconds: 50));
      deck.leave();
      await reopen();
      expect(deck.focusMs, 120000);
      expect(deck.completed, 0);
      expect(deck.streak, 1);
      expect(deck.tasks, isEmpty);
      expect(deck.session, isNull);
    });

    test('调权保留已完成的同一主题，重新安排后的新主题不继承勾选', () async {
      final first = deck.tasks.first;
      deck.toggle(first);
      final subject = deck.exam.subjects.first;
      deck.putSubject(subject.name, 4, replace: subject);
      expect(deck.tasks.where(deck.isDone), hasLength(1));
      deck.setExam(date: time.add(const Duration(days: 2)), minutes: 75);
      await reopen();
      expect(deck.tasks.where(deck.isDone), isEmpty);
      expect(deck.exam.minutes, 75);
      expect(deck.exam.subjects.first.weight, 4);
      expect(deck.completed, 1);
    });

    test('提前结束、跳过记录和休息，跳过的错题继续保留', () {
      deck.start();
      time = time.add(const Duration(minutes: 3));
      deck.finishFocus();
      deck.startRest(saveNote: false);
      deck.skipRest();
      deck.answer();
      deck.skipReviews();
      expect(deck.session!.stage, Stage.summary);
      expect(deck.session!.skipped, 2);
      expect(deck.dueNotes, hasLength(2));
      expect(deck.focusMs, 180000);
      deck.leave();
      deck.go(2);
      deck.openReviews();
      deck.answer(remembered: true);
      deck.answer(remembered: true);
      deck.leave();
      expect(deck.tab, 2);
      deck.start();
      deck.finishFocus();
      deck.startRest(saveNote: false);
      deck.skipRest();
      expect(deck.session!.stage, Stage.summary);
    });
  });
}
