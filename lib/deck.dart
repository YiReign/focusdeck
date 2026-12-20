import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'session.dart';
import 'study.dart';

class Deck extends ChangeNotifier {
  Deck(this._prefs, {DateTime Function()? clock}) : now = clock ?? DateTime.now {
    today = dateOnly(now());
    final saved = _prefs.getString(_key);
    if (saved == null) {
      exam = Exam.example(today);
      _save();
    } else {
      final data = jsonDecode(saved) as Json;
      exam = Exam.fromJson(data['exam'] as Json);
      dailyMs.addAll(Map<String, int>.from(data['dailyMs'] as Map));
      for (final entry in (data['done'] as Json).entries) {
        _done[entry.key] = Set<String>.from(entry.value as List);
      }
      final legacy = data['version'] == null;
      final savedTab = data['tab'] as int;
      if (legacy) {
        // Progress moved from the fourth tab to the third.
        tab = switch (savedTab) { 1 => 1, 3 => 2, _ => 0 };
      } else if (savedTab >= 0 && savedTab < tabCount) {
        tab = savedTab;
      }
      preset = data['preset'] as int;
      freeSubject = data['freeSubject'] as String;
      final savedRun = data['session'] as Json?;
      if (savedRun != null) {
        if (Stage.values.any((stage) => stage.name == savedRun['stage'])) {
          session = Session.fromJson(savedRun);
        } else {
          tab = 0;
        }
      }
      if (legacy) _save();
    }
    refresh();
  }

  static const _key = 'focusdeck.study.v1';
  final SharedPreferences _prefs;
  final DateTime Function() now;
  late DateTime today;
  late Exam exam;
  String? recentTaskId;
  final Map<String, int> dailyMs = {};
  final Map<String, Set<String>> _done = {};
  Timer? _alarm;
  bool _disposed = false;
  bool saveFailed = false;
  bool _writing = false;
  String? _pending;

  static const tabCount = 3;
  int tab = 0;
  int preset = 25;
  String freeSubject = '';
  Session? session;

  String get _day => dayKey(today);
  List<StudyTask> get tasks => makePlan(exam, today);
  bool isDone(StudyTask task) => _done[_day]?.contains(task.id) ?? false;
  int get completed => _done.values.fold<int>(0, (sum, ids) => sum + ids.length);
  int get focusMs => dailyMs.values.fold<int>(0, (sum, ms) => sum + ms);
  int get streak => streakDays(today, (day) {
        return (dailyMs[day] ?? 0) > 0 || (_done[day]?.isNotEmpty ?? false);
      });

  void go(int index) {
    if (session != null || index == tab || index < 0 || index >= tabCount) return;
    tab = index;
    _changed();
  }

  void chooseSubject(String name) {
    freeSubject = name;
    _changed();
  }

  void setExam({String? name, DateTime? date, int? minutes}) {
    exam.name = name ?? exam.name;
    exam.date = date ?? exam.date;
    exam.minutes = minutes ?? exam.minutes;
    _changed();
  }

  void putSubject(String name, int weight, {Subject? replace}) {
    if (replace == null) {
      exam.subjects.add(Subject(_newId(), name, weight));
    } else {
      final index = exam.subjects.indexOf(replace);
      if (index < 0) return;
      exam.subjects[index] = Subject(replace.id, name, weight);
      if (freeSubject == replace.name) freeSubject = name;
    }
    _changed();
  }

  void deleteSubject(Subject subject) {
    exam.subjects.remove(subject);
    if (freeSubject == subject.name) freeSubject = '';
    _changed();
  }

  void toggle(StudyTask task) {
    final ids = _done.putIfAbsent(_day, () => <String>{});
    if (recentTaskId == task.id) recentTaskId = null;
    if (!ids.add(task.id)) ids.remove(task.id);
    _changed();
  }

  String _newId() => DateTime.now().microsecondsSinceEpoch.toString();

  void start({StudyTask? task, int? minutes}) {
    if (session != null) return;
    if (minutes != null) preset = minutes;
    recentTaskId = null;
    final time = now();
    session = Session(
      minutes: task?.minutes ?? preset,
      subject: task?.subject ?? freeSubject,
      startDay: dayKey(time),
      taskId: task?.id,
      topic: task?.topic ?? '',
    )..sinceMs = time.millisecondsSinceEpoch;
    _changed();
  }

  void togglePause() {
    final run = session;
    if (run == null || run.stage != Stage.focus) return;
    final time = now();
    if (run.sinceMs == null) {
      run.sinceMs = time.millisecondsSinceEpoch;
    } else {
      run.settle(time, dailyMs);
      if (run.remaining(time) == 0) _finish(run, time);
    }
    _changed();
  }

  void finishFocus() {
    final run = session;
    if (run == null || run.stage != Stage.focus) return;
    _finish(run, now());
    _changed();
  }

  void _finish(Session run, DateTime time) {
    run.settle(time, dailyMs);
    run.stage = Stage.rest;
    run.sinceMs = time.millisecondsSinceEpoch;
  }

  void _returnToPlan(Session run) {
    recentTaskId = run.startDay == _day ? run.taskId : null;
    tab = 0;
    session = null;
  }

  void leave() {
    final run = session;
    if (run == null) return;
    if (run.stage == Stage.rest) {
      _returnToPlan(run);
    } else {
      run.settle(now(), dailyMs);
      session = null;
    }
    _changed();
  }

  // A backgrounded timer can pass both deadlines before the next refresh.
  void refresh() {
    final time = now();
    final date = dateOnly(time);
    if (date != today) recentTaskId = null;
    today = date;
    final run = session;
    if (run != null && run.sinceMs != null && run.remaining(time) == 0) {
      if (run.stage == Stage.focus) {
        final end = run.sinceMs! + run.durationMs - run.workedMs;
        _finish(run, DateTime.fromMillisecondsSinceEpoch(end));
      }
      if (run.remaining(time) == 0) _returnToPlan(run);
      _save();
    }
    _schedule();
    notifyListeners();
  }

  void _schedule() {
    _alarm?.cancel();
    final time = now();
    var ms = shiftDate(today, 1).difference(time).inMilliseconds;
    final run = session;
    if (run != null && run.sinceMs != null) {
      final remaining = run.remaining(time);
      if (remaining < ms) ms = remaining;
    }
    _alarm = Timer(Duration(milliseconds: ms + 1), refresh);
  }

  void _changed() {
    _save();
    _schedule();
    notifyListeners();
  }

  void _save() {
    _pending = jsonEncode({
      'version': 2,
      'exam': exam.toJson(),
      'dailyMs': dailyMs,
      'done': _done.map((key, ids) => MapEntry(key, ids.toList())),
      'tab': tab,
      'preset': preset,
      'freeSubject': freeSubject,
      'session': session?.toJson(),
    });
    if (!_writing) unawaited(_flush());
  }

  // Serialize platform writes. Keep only the newest snapshot.
  Future<void> _flush() async {
    _writing = true;
    while (_pending != null) {
      final data = _pending!;
      _pending = null;
      bool failed;
      try {
        failed = !await _prefs.setString(_key, data);
      } catch (_) {
        failed = true;
      }
      if (failed != saveFailed && !_disposed) {
        saveFailed = failed;
        notifyListeners();
      }
    }
    _writing = false;
  }

  void retrySave() => _save();

  @override
  void dispose() {
    _disposed = true;
    _alarm?.cancel();
    super.dispose();
  }
}
