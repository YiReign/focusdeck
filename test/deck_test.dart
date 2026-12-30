import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:focusdeck/curriculum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusdeck/deck.dart';
import 'package:focusdeck/session.dart';
import 'package:focusdeck/study.dart';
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

    test('主题色独立保存，缺失或无效时回退到蓝色', () async {
      expect(deck.accent, AccentColor.blue);
      await Future<void>.delayed(Duration.zero);
      final plan = prefs.getString(key);
      deck.setAccent(AccentColor.green);
      deck.setAccent(AccentColor.pink);
      await reopen();
      expect(deck.accent, AccentColor.pink);
      expect(prefs.getInt('accent_color'), AccentColor.pink.argb);
      expect(prefs.getString(key), plan);

      await prefs.setInt('accent_color', 0);
      await reopen();
      expect(deck.accent, AccentColor.blue);
    });

    test('浅色背景独立保存，连续切换保留最后一项，无效值回退到浅灰', () async {
      expect(deck.background, BackgroundColor.lightGray);
      await Future<void>.delayed(Duration.zero);
      final plan = prefs.getString(key);
      deck.setBackground(BackgroundColor.white);
      deck.setAccent(AccentColor.purple);
      deck.setBackground(BackgroundColor.beige);
      await reopen();
      expect(deck.background, BackgroundColor.beige);
      expect(prefs.getInt('background_color'), 0xFFFAF6EF);
      expect(deck.accent, AccentColor.purple);
      expect(prefs.getString(key), plan);

      await prefs.setInt('background_color', 0);
      await reopen();
      expect(deck.background, BackgroundColor.lightGray);
      expect(deck.accent, AccentColor.purple);
    });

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

    group('Timer alerts', () {
      const channel = MethodChannel('focusdeck/timer');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      Future<void> flush() => Future<void>.delayed(Duration.zero);

      setUp(() {
        calls.clear();
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          if (call.method == 'requestPermission') {
            throw PlatformException(code: 'denied');
          }
          return null;
        });
      });
      tearDown(() => messenger.setMockMethodCallHandler(channel, null));

      test(
        'First start requests once, denial still allows both completion cues',
        () async {
          await reopen();
          expect(calls, isEmpty);
          final start = time.millisecondsSinceEpoch;
          deck.start(minutes: 1);
          await flush();
          expect(calls.map((c) => c.method), ['requestPermission', 'schedule']);
          final args = calls.last.arguments as Map;
          expect(args['focus'], start + 60000);
          expect(args['rest'], start + 360000);
          expect(args['focusMessage'], contains('专注'));
          time = time.add(const Duration(minutes: 1));
          deck.refresh();
          deck.refresh();
          time = time.add(const Duration(minutes: 5));
          deck.refresh();
          deck.refresh();
          await flush();
          expect(
            calls.where((c) => c.method == 'elapsed').map((c) => c.arguments),
            ['focus', 'rest'],
          );
          await reopen();
          deck.start();
          await flush();
          expect(
            calls.where((c) => c.method == 'requestPermission'),
            hasLength(1),
          );
        },
      );

      test(
        'Pause, resume, early finish, skip and recovery update pending alerts',
        () async {
          deck.start(minutes: 1);
          await flush();
          time = time.add(const Duration(seconds: 20));
          deck.togglePause();
          await flush();
          expect(calls.last.method, 'cancel');
          time = time.add(const Duration(minutes: 3));
          deck.togglePause();
          await flush();
          expect(
            calls.last.arguments['focus'],
            time.millisecondsSinceEpoch + 40000,
          );
          deck.finishFocus();
          await flush();
          expect(calls.last.arguments['focus'], isNull);
          expect(
            calls.last.arguments['rest'],
            time.millisecondsSinceEpoch + Session.breakMs,
          );
          deck.leave();
          await flush();
          expect(calls.last.method, 'cancel');
          deck.start(minutes: 1);
          await flush();
          time = time.add(const Duration(minutes: 7));
          await reopen();
          await flush();
          expect(deck.session, isNull);
          expect(calls.last.method, 'cancel');
          expect(calls.where((c) => c.method == 'elapsed'), isEmpty);
        },
      );

      test(
        'Leaving during the permission prompt cannot revive an alert',
        () async {
          final answer = Completer<void>();
          messenger.setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            if (call.method == 'requestPermission') await answer.future;
            return null;
          });
          deck.start();
          deck.leave();
          answer.complete();
          await flush();
          expect(calls.map((c) => c.method), ['requestPermission', 'cancel']);
        },
      );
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

    test(
      'Rebalance trims the last pending auto tasks and survives restart',
      () async {
        expect(deck.overBudgetMinutes, 0);
        final original = deck.tasks;
        deck.rebalance();
        expect(deck.tasks.map((t) => t.minutes), [30, 30, 30]);
        deck.toggle(original.last);
        deck.putTask('Essay', 35, null);
        deck.moveTask(3, 0);
        expect(deck.overBudgetMinutes, 35);
        deck.rebalance();
        await reopen();
        expect(deck.overBudgetMinutes, 0);
        expect(deck.tasks.map((t) => t.minutes), [35, 25, 30]);
        expect(deck.tasks.first.manual, isTrue);
        expect(deck.tasks[1].chapterId, original.first.chapterId);
        expect(deck.isDone(deck.tasks.last), isTrue);
        time = shiftDate(time, 1);
        deck.refresh();
        expect(deck.tasks.last.carriedOver, isTrue);
        expect(deck.overBudgetMinutes, 35);
        deck.rebalance();
        expect(deck.tasks.last.minutes, 35);
        expect(deck.tasks.plannedMinutes, 90);
      },
    );

    test(
      'Manual work can exceed the entire budget, even after rebalancing',
      () {
        deck.putTask('Project', 110, null);
        expect(deck.overBudgetMinutes, 110);
        deck.rebalance();
        expect(deck.tasks.single.minutes, 110);
        expect(deck.tasks.any(deck.canTrim), isFalse);
        expect(deck.overBudgetMinutes, 20);
        deck.rebalance();
        expect(deck.tasks.single.topic, 'Project');
        deck.putTask('Shorter', 15, null, replace: deck.tasks.single);
        expect(deck.overBudgetMinutes, 0);
      },
    );

    test(
      'Moving the exam closer rearranges the plan before adding a manual task',
      () {
        deck.setup('US', 8, [deck.curriculum.books['US']!.first]);
        expect(deck.tasks.map((t) => t.minutes), [45, 45]);
        deck.setExam(date: shiftDate(time, 3));
        expect(deck.tasks.map((t) => t.minutes), [18, 18, 18, 18, 18]);
        deck.putTask('Make flashcards', 10, null);
        expect(deck.overBudgetMinutes, 10);
        deck.rebalance();
        expect(deck.tasks.map((t) => t.minutes), [18, 18, 18, 18, 8, 10]);
        final first = deck.tasks.first;
        deck.toggle(first);
        deck.toggleChapter(deck.chapterFor(first)!);
        expect(deck.exam.subjects.single.coverage, 1 / 8);
        expect(deck.overBudgetMinutes, 0);
      },
    );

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
      'Auto edits, order and deletions expire while manual tasks carry over',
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
        expect(
          deck.tasks.where((t) => t.chapterId == null).single.topic,
          'Write',
        );
        expect(deck.tasks.last.carriedOver, isTrue);
      },
    );

    test(
      'Upgrade restores old chapter links and distinguishes manual IDs',
      () async {
        final task = deck.tasks.first;
        deck.putTask('Edited', 15, null, replace: task);
        deck.putTask('Personal', 15, null);
        await Future<void>.delayed(Duration.zero);
        final saved = jsonDecode(prefs.getString(key)!) as Json;
        saved
          ..['version'] = 4
          ..remove('rotation');
        for (final item in saved['edits']) {
          item
            ..remove('manual')
            ..remove('carriedOver')
            ..['chapterId'] = null;
        }
        await prefs.setString(key, jsonEncode(saved));
        await reopen();
        expect(deck.tasks.first.chapterId, task.chapterId);
        time = time.add(const Duration(days: 1));
        await reopen();
        expect(deck.tasks.last.topic, 'Personal');
        expect(deck.tasks.last.carriedOver, isTrue);
        expect(deck.tasks.map((t) => t.topic), isNot(contains('Edited')));
      },
    );

    for (final coldStart in [false, true]) {
      test(
        'Only unfinished manual tasks cross midnight (restart: $coldStart)',
        () async {
          deck.putTask('Pending', 17, deck.exam.subjects.first);
          final pending = deck.tasks.last;
          deck.putTask('Completed', 12, null);
          deck.toggle(deck.tasks.last);
          time = time.add(const Duration(days: 1));
          if (coldStart) {
            await reopen();
          } else {
            deck.refresh();
          }
          final carried = deck.tasks.where((t) => t.manual).single;
          expect(carried.id, pending.id);
          expect(carried.subjectId, pending.subjectId);
          expect(carried.minutes, 17);
          expect(carried.carriedOver, isTrue);
          deck.putTask('Revised', 15, null, replace: carried);
          await reopen();
          expect(deck.tasks.last.topic, 'Revised');
          expect(deck.tasks.last.carriedOver, isTrue);
          deck.toggle(deck.tasks.last);
          time = time.add(const Duration(days: 1));
          await reopen();
          expect(deck.tasks.any((t) => t.manual), isFalse);
          expect(deck.completed, 2);
        },
      );
    }

    test('Chapter links survive edits, subject renames and restart', () async {
      final task = deck.tasks.first;
      final subject = deck.exam.subjects.firstWhere(
        (s) => s.id == task.subjectId,
      );
      deck.putTask('Revised', 12, subject, replace: task);
      deck.putSubject('Renamed', 4, replace: subject);
      await reopen();
      final edited = deck.tasks.firstWhere((t) => t.id == task.id);
      expect(edited.subject, 'Renamed');
      expect(edited.chapterId, task.chapterId);
      expect(deck.chapterFor(edited)?.title, task.topic);
      expect(edited.manual, isFalse);
    });

    test('Coverage is per subject and handles an empty chapter list', () {
      final first = deck.exam.subjects.first;
      expect(first.coverage, 0);
      deck.toggleChapter(first.chapters.first);
      expect(first.completedChapters, 1);
      expect(first.coverage, 1 / first.chapters.length);
      expect(deck.exam.subjects.last.coverage, 0);
      expect(const Subject('empty', 'Empty', 1).coverage, 0);
    });

    test(
      'Rotation survives restarts, budget changes and chapter completion',
      () async {
        deck.setup('US', 8, [deck.curriculum.books['US']!.first]);
        final chapters = deck.exam.subjects.single.chapters;
        expect(deck.tasks.map((t) => t.chapterId), [
          chapters[0].id,
          chapters[1].id,
        ]);
        time = time.add(const Duration(days: 1));
        await reopen();
        deck.setExam(minutes: 15);
        deck.toggleChapter(deck.exam.subjects.single.chapters.first);
        expect(deck.tasks.single.chapterId, chapters[2].id);
        await reopen();
        expect(deck.tasks.single.chapterId, chapters[2].id);
        time = time.add(const Duration(days: 1));
        deck.refresh();
        expect(deck.tasks.single.chapterId, chapters[3].id);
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
