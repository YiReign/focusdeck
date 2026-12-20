import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:focusdeck/deck.dart';
import 'package:focusdeck/session.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'study_test.dart' as pure;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('计划、打卡和计时遵循纯 Dart 规则', pure.main);

  late DateTime time;
  late SharedPreferences prefs;
  late Deck deck;

  group('本地学习流程', () {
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

    test('旧版进度标签迁移，无法继续的阶段安全返回今日', () async {
      const key = 'focusdeck.study.v1';
      deck.toggle(deck.tasks.first);
      await Future<void>.delayed(Duration.zero);
      final saved = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
      saved.remove('version');
      saved['tab'] = 3;
      await prefs.setString(key, jsonEncode(saved));
      await reopen();
      expect(deck.tab, 2);
      await reopen();
      expect(deck.tab, 2);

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
  });
}
