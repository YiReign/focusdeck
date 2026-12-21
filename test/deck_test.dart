import 'dart:convert';
import 'dart:io';

import 'package:focusdeck/curriculum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusdeck/deck.dart';
import 'package:focusdeck/session.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'study_test.dart' as pure;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('计划、打卡和计时遵循纯 Dart 规则', pure.main);

  final raw = File('assets/curriculum.json').readAsStringSync();
  late DateTime time;
  late SharedPreferences prefs;
  late Deck deck;

  group('本地学习流程', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      time = DateTime(2026, 12, 20, 10);
      deck = Deck(prefs, Curriculum(prefs, raw), clock: () => time);
      expect(deck.needsSetup, isTrue);
      deck.setup('CN', 8, deck.curriculum.books['CN']!.take(3).toList());
    });

    tearDown(() => deck.dispose());

    Future<void> reopen() async {
      await Future<void>.delayed(Duration.zero);
      deck.dispose();
      await prefs.reload();
      deck = Deck(prefs, Curriculum(prefs, raw), clock: () => time);
    }

    const key = 'focusdeck.study.v1';

    Future<void> restoreLegacyPlan() async {
      await Future<void>.delayed(Duration.zero);
      final saved = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
      saved
        ..remove('guideVersion')
        ..['version'] = 3
        ..['needsSetup'] = false
        ..['guide'] = false;
      await prefs.setString(key, jsonEncode(saved));
      await reopen();
    }

    test('旧存档首次进入新版引导，跳过保留计划和偏好，清数据后重新引导', () async {
      deck.toggle(deck.tasks.first);
      deck.putTask('Keep this', 10, null);
      deck.setTransparent(false);
      await restoreLegacyPlan();
      expect(deck.needsSetup, isTrue);
      await reopen();
      expect(deck.needsSetup, isTrue);
      deck.skipGuide();
      await reopen();
      expect(deck.needsSetup, isFalse);
      expect(deck.guide, isFalse);
      expect(deck.tasks.last.topic, 'Keep this');
      expect(deck.isDone(deck.tasks.first), isTrue);
      expect(deck.transparent, isFalse);
      await prefs.clear();
      await reopen();
      expect(deck.needsSetup, isTrue);
      expect(deck.transparent, isTrue);
      expect(deck.tasks, isEmpty);
    });

    test('升级先恢复计时，返回后完成引导，重启不再引导', () async {
      deck.start(task: deck.tasks.first);
      await restoreLegacyPlan();
      expect(deck.session, isNotNull);
      expect(deck.needsSetup, isFalse);
      deck.leave();
      expect(deck.needsSetup, isTrue);
      deck.setup('US', 8, [deck.curriculum.books['US']!.first]);
      expect(deck.exam.subjects.single.chapters, isNotEmpty);
      expect(deck.guide, isTrue);
      deck.toggle(deck.tasks.first);
      await reopen();
      expect(deck.guide, isFalse);
      expect(deck.needsSetup, isFalse);
      expect(deck.completed, 1);
    });

    test(
      'Guide restores the focused task and never returns after dismissal',
      () async {
        final task = deck.tasks.first;
        deck.start(task: task);
        deck.finishFocus();
        deck.leave();
        await reopen();
        expect(deck.guide, isTrue);
        expect(deck.recentTaskId, task.id);
        deck.skipGuide();
        deck.setTransparent(false);
        await reopen();
        expect(deck.guide, isFalse);
        expect(deck.transparent, isFalse);
        expect(deck.completed, 0);
      },
    );

    test('升级后保留进度，旧标签和无法继续的阶段安全返回今日', () async {
      deck.toggle(deck.tasks.first);
      await Future<void>.delayed(Duration.zero);
      final saved = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
      saved.remove('version');
      saved['tab'] = 3;
      await prefs.setString(key, jsonEncode(saved));
      await reopen();
      expect(deck.tab, 0);
      expect(deck.completed, 1);
      deck.go(2);
      await reopen();
      expect(deck.tab, 0);

      saved['session'] = {'stage': 'obsolete'};
      await prefs.setString(key, jsonEncode(saved));
      await reopen();
      expect(deck.tab, 0);
      expect(deck.session, isNull);
      expect(deck.completed, 1);
    });

    test('专注到时开始休息，回到今日后手动打勾，进度可恢复', () async {
      final task = deck.tasks.last;
      deck.start(task: task);
      expect(deck.session!.subject, task.subject);
      expect(deck.session!.topic, task.topic);
      time = time.add(Duration(minutes: task.minutes));
      deck.refresh();
      expect(deck.session!.stage, Stage.rest);
      expect(deck.session!.remaining(time), Session.breakMs);
      expect(deck.isDone(task), isFalse);
      expect(deck.focusMs, task.minutes * 60000);

      time = time.add(const Duration(minutes: 2));
      await reopen();
      expect(deck.session!.remaining(time), 3 * 60000);
      time = time.add(const Duration(minutes: 3));
      deck.refresh();
      expect(deck.session, isNull);
      expect(deck.tab, 0);
      expect(deck.recentTaskId, task.id);
      expect(deck.completed, 0);
      deck.toggle(task);
      await reopen();
      expect(deck.isDone(task), isTrue);
      expect(deck.completed, 1);
      expect(deck.focusMs, task.minutes * 60000);
      deck.toggle(task);
      expect(deck.completed, 0);
    });

    test('后台跨过专注和休息，重启只累计专注时长', () async {
      deck.go(1);
      deck.start(minutes: 45);
      time = time.add(const Duration(hours: 1));
      await reopen();
      expect(deck.tab, 0);
      expect(deck.session, isNull);
      expect(deck.focusMs, 45 * 60000);
      expect(deck.completed, 0);
    });

    test('空科目可自由专注，暂停、重启、继续和退出只统计实际时长', () async {
      for (final subject in [...deck.exam.subjects]) {
        deck.deleteSubject(subject);
      }
      deck.go(1);
      deck.start(minutes: 15);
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

    test('调权和调整日期后保留相同章节的完成记录', () async {
      final first = deck.tasks.first;
      deck.toggle(first);
      final subject = deck.exam.subjects.first;
      deck.putSubject(subject.name, 4, replace: subject);
      expect(deck.tasks.where(deck.isDone), hasLength(1));
      deck.setExam(date: time.add(const Duration(days: 2)), minutes: 75);
      await reopen();
      expect(deck.tasks.where(deck.isDone), hasLength(1));
      expect(deck.exam.minutes, 75);
      expect(deck.exam.subjects.first.weight, 4);
      expect(deck.completed, 1);
    });

    test('选科目后提前结束并跳过休息，只记实际用时', () async {
      deck.go(1);
      deck.chooseSubject('物理');
      deck.start(minutes: 25);
      expect(deck.session!.subject, '物理');
      time = time.add(const Duration(minutes: 3));
      deck.finishFocus();
      expect(deck.session!.stage, Stage.rest);
      deck.leave();
      await reopen();
      expect(deck.session, isNull);
      expect(deck.tab, 0);
      expect(deck.focusMs, 180000);
      expect(deck.completed, 0);
    });

    test('Chapter edits update automatic tasks and survive restart', () async {
      final subject = deck.exam.subjects.first;
      final initialCount = subject.chapters.length;
      final first = subject.chapters.first;
      deck.putChapter(subject, 'Shapes', replace: first);
      expect(deck.tasks.first.topic, 'Shapes');
      deck.toggleChapter(first);
      expect(deck.tasks.first.chapterId, isNot(first.id));
      deck.putChapter(subject, 'Extension');
      deck.deleteChapter(subject, subject.chapters[1]);
      deck.setLanguage('en');
      await reopen();
      final saved = deck.exam.subjects.first.chapters;
      expect(saved.first.done, isTrue);
      expect(saved.first.title, 'Shapes');
      expect(saved.last.title, 'Extension');
      expect(saved.length, initialCount);
      expect(deck.language, 'en');
      expect(deck.needsSetup, isFalse);
    });

    test(
      'Today overrides, order and deleted tasks expire at midnight',
      () async {
        final subject = deck.exam.subjects.last;
        final first = deck.tasks.first;
        deck.putTask('Lab', 17, subject, replace: first);
        deck.putTask('Write', 14, null);
        deck.moveTask(deck.tasks.length - 1, 0);
        deck.deleteTask(deck.tasks.last);
        deck.setExam(name: 'Final');
        await reopen();
        expect(deck.tasks.map((t) => t.topic), [
          'Write',
          'Lab',
          deck.exam.subjects[1].chapters.first.title,
        ]);
        expect(deck.tasks[1].minutes, 17);
        expect(deck.tasks[1].subject, subject.name);
        time = time.add(const Duration(days: 1));
        deck.refresh();
        expect(deck.tasks.map((t) => t.topic), isNot(contains('Lab')));
        expect(deck.tasks.every((t) => t.chapterId != null), isTrue);
      },
    );

    test('The countdown increases coverage and excludes finished chapters', () {
      deck.setup('US', 8, [deck.curriculum.books['US']!.first]);
      final subject = deck.exam.subjects.single;
      expect(deck.tasks.length, 2);
      deck.setExam(date: time.add(const Duration(days: 1)));
      expect(
        deck.tasks.map((t) => t.topic),
        subject.chapters.map((c) => c.title),
      );
      for (final chapter in subject.chapters) {
        deck.toggleChapter(chapter);
        expect(deck.tasks.where((t) => t.chapterId == chapter.id), isEmpty);
      }
      expect(deck.tasks, isEmpty);
      deck.putTask('Independent reading', 25, null);
      expect(deck.tasks.single.topic, 'Independent reading');
    });

    test(
      'A new course keeps activity without inheriting task checkmarks',
      () async {
        deck.toggle(deck.tasks.first);
        deck.setExam(name: '期末考试');
        deck.setup('US', 8, [deck.curriculum.books['US']!.first]);
        await reopen();
        expect(deck.completed, 1);
        expect(deck.tasks.where(deck.isDone), isEmpty);
        expect(deck.exam.name, '期末考试');
        expect(deck.language, 'en');
      },
    );
  });
}
