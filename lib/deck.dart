import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'curriculum.dart';
import 'session.dart';
import 'study.dart';
import 'timer_alerts.dart';

enum AccentColor {
  blue(0xFF1E88E5),
  red(0xFFE53935),
  green(0xFF43A047),
  orange(0xFFFB8C00),
  purple(0xFF8E24AA),
  pink(0xFFD81B60);

  const AccentColor(this.argb);
  final int argb;
}

enum BackgroundColor {
  white(0xFFFFFFFF),
  lightGray(0xFFF5F7FA),
  blueGray(0xFFEEF2F7),
  beige(0xFFFAF6EF),
  pinkGray(0xFFFAF1F2),
  greenGray(0xFFF0F5F0);

  const BackgroundColor(this.argb);
  final int argb;
}

class Deck extends ChangeNotifier {
  Deck(this._prefs, this.curriculum, {DateTime Function()? clock})
    : now = clock ?? DateTime.now {
    today = dateOnly(now());
    final savedAccent = _prefs.get(_accentKey);
    _accent = AccentColor.values.firstWhere(
      (color) => color.argb == savedAccent,
      orElse: () => AccentColor.blue,
    );
    final savedBackground = _prefs.get(_backgroundKey);
    _background = BackgroundColor.values.firstWhere(
      (color) => color.argb == savedBackground,
      orElse: () => BackgroundColor.lightGray,
    );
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
      // Legacy flags cannot establish that this version was ever shown.
      _guideVersion = data['guideVersion'] ?? 0;
      guide = _guideVersion == _currentGuide && data['guide'] == true;
      transparent = data['transparent'] ?? true;
      _defaultExamName = data['defaultExamName'] ?? false;
      region = data['region'] ?? 'CN';
      language = data['language'] ?? (region == 'CN' ? 'zh' : 'en');
      grade = data['grade'] ?? 7;
      _rotation = ChapterRotation(data['rotation'] ?? const {});
      // Restore the saved day first. Refresh handles a cold start across
      // midnight exactly like an open app, using that day's completion IDs.
      final editDay = DateTime.tryParse(data['editDay'] ?? '');
      if (editDay != null) {
        today = editDay;
        recentTaskId = data['recentTaskId'];
        for (final item in data['edits']) {
          final task = StudyTask.fromJson(item);
          _edits[task.id] = task;
        }
        _removed.addAll(List<String>.from(data['removed']));
        _order.addAll(List<String>.from(data['order']));
      }
      preset = data['preset'] as int;
      freeSubject = data['freeSubject'] as String;
      final savedRun = data['session'] as Json?;
      if (savedRun != null &&
          Stage.values.any((stage) => stage.name == savedRun['stage'])) {
        session = Session.fromJson(savedRun);
      }
      if (data['version'] != _schema && today == dateOnly(now())) _save();
    }
    refresh(catchingUp: true);
  }

  static const _key = 'focusdeck.study.v1';
  static const _accentKey = 'accent_color';
  static const _backgroundKey = 'background_color';
  final SharedPreferences _prefs;
  final Curriculum curriculum;
  static const _schema = 5;
  static const _currentGuide = 1;
  // Version of the course guide completed or skipped. The remaining Today
  // hints resume independently, without asking for courses again.
  int _guideVersion = 0;
  bool _replaying = false;
  bool get needsSetup =>
      session == null && (_replaying || _guideVersion < _currentGuide);
  bool guide = false;
  bool transparent = true;
  late AccentColor _accent;
  AccentColor get accent => _accent;
  late BackgroundColor _background;
  BackgroundColor get background => _background;

  bool _defaultExamName = true;
  String region = 'CN';
  String language = 'en';
  int grade = 7;
  ChapterRotation _rotation = ChapterRotation();
  final Map<String, StudyTask> _edits = {};
  final Set<String> _removed = {};
  final List<String> _order = [];
  final DateTime Function() now;
  late DateTime today;
  late Exam exam;
  String? recentTaskId;
  final Map<String, int> dailyMs = {};
  final Map<String, Set<String>> _done = {};
  Timer? _alarm;
  late final _alerts = TimerAlerts(_prefs);
  bool _disposed = false;
  bool _planSaveFailed = false;
  final _failedColors = <String>{};
  final _writingColors = <String>{};
  bool get saveFailed => _planSaveFailed || _failedColors.isNotEmpty;
  bool _writing = false;
  String? _pending;

  static const tabCount = 3;
  int tab = 0;
  int preset = 25;
  String freeSubject = '';
  Session? session;

  String get _day => dayKey(today);
  Iterable<StudyTask> get _automatic => makePlan(
    exam,
    today,
    chinese: language == 'zh',
    rotation: _rotation,
    completed: _done[_day] ?? const {},
  ).where((task) => !_removed.contains(task.id));

  List<StudyTask> get tasks {
    final plan = <String, StudyTask>{
      for (final task in _automatic) task.id: task,
      ..._edits,
    };
    return [
      for (final id in _order)
        if (plan.containsKey(id)) plan.remove(id)!,
      ...plan.values,
    ];
  }

  int get overBudgetMinutes => tasks.overBudgetMinutes(exam.minutes);

  bool canTrim(StudyTask task) => !task.manual && !isDone(task);

  // Keep the student's ordering and shorten the last unfinished blocks first.
  void rebalance() {
    final plan = tasks;
    var excess = plan.overBudgetMinutes(exam.minutes);
    if (excess == 0) return;
    for (final task in plan.reversed.where(canTrim)) {
      if (task.minutes > excess) {
        _edits[task.id] = task.copyWith(minutes: task.minutes - excess);
        break;
      }
      _edits.remove(task.id);
      _removed.add(task.id);
      _order.remove(task.id);
      if (task.id == recentTaskId) recentTaskId = null;
      excess -= task.minutes;
      if (excess == 0) break;
    }
    _changed();
  }

  void _rollOver(DateTime date) {
    _rotation.record(_automatic);
    _edits.removeWhere((_, task) => !task.manual || isDone(task));
    _edits.updateAll((_, task) => task.copyWith(carriedOver: true));
    _clearDailyOrder();
    today = date;
  }

  void _clearDailyOrder() {
    _removed.clear();
    _order.clear();
    recentTaskId = null;
  }

  void setTransparent(bool value) {
    transparent = value;
    _changed();
  }

  void setAccent(AccentColor color) {
    if (_accent == color) return;
    _accent = color;
    notifyListeners();
    unawaited(_saveColor(_accentKey));
  }

  void setBackground(BackgroundColor color) {
    if (_background == color) return;
    _background = color;
    notifyListeners();
    unawaited(_saveColor(_backgroundKey));
  }

  // Coalesce rapid taps independently for each preference.
  Future<void> _saveColor(String key) async {
    if (!_writingColors.add(key)) return;
    int current() => key == _accentKey ? _accent.argb : _background.argb;
    int argb;
    bool failed;
    do {
      argb = current();
      try {
        failed = !await _prefs.setInt(key, argb);
      } catch (_) {
        failed = true;
      }
    } while (argb != current());
    _writingColors.remove(key);
    final changed = failed ? _failedColors.add(key) : _failedColors.remove(key);
    if (!_disposed && changed) notifyListeners();
  }

  void replayGuide() {
    _replaying = true;
    tab = 0;
    notifyListeners();
  }

  void _finishSetup() {
    _guideVersion = _currentGuide;
    _replaying = false;
  }

  void skipGuide({String? locale}) {
    if (locale != null) _changeLanguage(locale);
    guide = false;
    _finishSetup();
    _changed();
  }

  void setup(
    String code,
    int year,
    List<Book> books, {
    String? locale,
    DateTime? date,
    int? minutes,
  }) {
    region = code;
    grade = year;
    _changeLanguage(locale ?? (code == 'CN' ? 'zh' : 'en'));
    guide = needsSetup;
    // A new course must not inherit today's completions from the old one.
    final instance = '${_newId()}/';
    exam.date = date ?? exam.date;
    exam.minutes = minutes ?? exam.minutes;
    exam.subjects
      ..clear()
      ..addAll(books.map((b) => b.subject(year, instance: instance)));
    freeSubject = '';
    _finishSetup();
    _rotation = ChapterRotation();
    tab = 0;
    _edits.clear();
    _clearDailyOrder();
    _changed();
  }

  void _changeLanguage(String value) {
    if (_defaultExamName) {
      exam.name = value == 'zh' ? '期末考试' : 'Final exam';
    }
    language = value;
  }

  void setLanguage(String value) {
    _changeLanguage(value);
    _changed();
  }

  void putTask(
    String title,
    int minutes,
    Subject? subject, {
    StudyTask? replace,
  }) {
    final id = replace?.id ?? _newId();
    _edits[id] =
        replace?.copyWith(
          topic: title,
          minutes: minutes,
          subject: subject,
          clearSubject: subject == null,
        ) ??
        StudyTask(
          id,
          subject?.name ?? '',
          title,
          minutes,
          subjectId: subject?.id,
          manual: true,
        );
    _changed();
  }

  void deleteTask(StudyTask task) {
    _edits.remove(task.id);
    _removed.add(task.id);
    _order.remove(task.id);
    _done[_day]?.remove(task.id);
    _changed();
  }

  void moveTask(int from, int to) {
    final list = tasks;
    list.insert(to, list.removeAt(from));
    _order
      ..clear()
      ..addAll(list.map((t) => t.id));
    recentTaskId = null;
    _changed();
  }

  void putChapter(Subject subject, String title, {Chapter? replace}) {
    if (replace == null) {
      subject.chapters.add(Chapter(_newId(), title));
    } else {
      replace.title = title;
    }
    _changed();
  }

  void deleteChapter(Subject subject, Chapter chapter) {
    subject.chapters.remove(chapter);
    _changed();
  }

  void toggleChapter(Chapter chapter) {
    chapter.done = !chapter.done;
    _changed();
  }

  Chapter? chapterFor(StudyTask task) {
    if (task.chapterId == null) return null;
    // A task's subject can be changed in the editor. Chapter IDs remain
    // unique across the course, including after a subject rename.
    return exam.subjects
        .expand((s) => s.chapters)
        .where((c) => c.id == task.chapterId)
        .firstOrNull;
  }

  bool isDone(StudyTask task) => _done[_day]?.contains(task.id) ?? false;
  int get completed =>
      _done.values.fold<int>(0, (sum, ids) => sum + ids.length);
  int get focusMs => dailyMs.values.fold<int>(0, (sum, ms) => sum + ms);
  int get streak => streakDays(today, (day) {
    return (dailyMs[day] ?? 0) > 0 || (_done[day]?.isNotEmpty ?? false);
  });

  void go(int index) {
    if (session != null || index == tab || index < 0 || index >= tabCount) {
      return;
    }
    tab = index;
    notifyListeners();
  }

  void chooseSubject(String name) {
    freeSubject = name;
    _changed();
  }

  void setExam({String? name, DateTime? date, int? minutes}) {
    if (name != null) {
      exam.name = name;
      _defaultExamName = false;
    }
    exam.date = date ?? exam.date;
    exam.minutes = minutes ?? exam.minutes;
    _changed();
  }

  void putSubject(String name, int weight, {Subject? replace}) {
    if (replace == null) {
      exam.subjects.add(
        Subject(
          _newId(),
          name,
          weight,
          chapters: [
            for (final topic
                in language == 'zh'
                    ? ['核心概念', '例题', '综合练习']
                    : ['Key concepts', 'Worked examples', 'Practice'])
              Chapter(_newId(), topic),
          ],
        ),
      );
    } else {
      final index = exam.subjects.indexOf(replace);
      if (index < 0) return;
      exam.subjects[index] = Subject(
        replace.id,
        name,
        weight,
        chapters: replace.chapters,
      );
      _updateTaskSubjects(replace.id, exam.subjects[index]);
      if (freeSubject == replace.name) freeSubject = name;
    }
    _changed();
  }

  void _updateTaskSubjects(String id, Subject? subject) {
    _edits.updateAll(
      (_, t) => t.subjectId == id
          ? t.copyWith(subject: subject, clearSubject: subject == null)
          : t,
    );
  }

  void deleteSubject(Subject subject) {
    exam.subjects.remove(subject);
    _updateTaskSubjects(subject.id, null);
    if (freeSubject == subject.name) freeSubject = '';
    _changed();
  }

  void toggle(StudyTask task) {
    final ids = _done.putIfAbsent(_day, () => <String>{});
    if (recentTaskId == task.id) recentTaskId = null;
    if (ids.add(task.id)) {
      guide = false;
    } else {
      ids.remove(task.id);
    }
    _changed();
  }

  int _serial = 0;
  String _newId() => '${DateTime.now().microsecondsSinceEpoch}-${_serial++}';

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
    _alerts.sync(session, language, started: true);
    _changed();
  }

  void togglePause() {
    final run = session;
    if (run == null || run.stage != Stage.focus) return;
    final time = now();
    if (run.sinceMs == null) {
      run.sinceMs = time.millisecondsSinceEpoch;
    } else if (run.remaining(time) == 0) {
      refresh();
      return;
    } else {
      run.settle(time, dailyMs);
    }
    _alerts.sync(run, language);
    _changed();
  }

  void finishFocus() {
    final run = session;
    if (run == null || run.stage != Stage.focus) return;
    final time = now();
    if (run.sinceMs != null && run.remaining(time) == 0) {
      refresh();
      return;
    }
    _finish(run, time);
    _alerts.sync(run, language);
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
    _alerts.sync(null, language);
    _changed();
  }

  // A backgrounded timer can pass both deadlines before the next refresh.
  void refresh({bool catchingUp = false}) {
    final time = now();
    final date = dateOnly(time);
    final newDay = date != today;
    if (newDay) _rollOver(date);
    final run = session;
    if (run != null && run.sinceMs != null && run.remaining(time) == 0) {
      if (run.stage == Stage.focus) {
        final end = run.deadlineMs!;
        _finish(run, DateTime.fromMillisecondsSinceEpoch(end));
      }
      final breakOver = run.remaining(time) == 0;
      if (breakOver) _returnToPlan(run);
      if (!catchingUp) _alerts.elapsed(breakOver ? Stage.rest : Stage.focus);
      _save();
    } else if (newDay) {
      _save();
    }
    // Restore pending deadlines on launch/resume without replaying past cues.
    if (catchingUp && run != null) _alerts.sync(session, language);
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
      'version': _schema,
      'guideVersion': _guideVersion,
      'guide': guide,
      'transparent': transparent,
      'recentTaskId': recentTaskId,
      'defaultExamName': _defaultExamName,
      'region': region,
      'language': language,
      'grade': grade,
      'rotation': _rotation.toJson(),
      'editDay': _day,
      'edits': _edits.values.map((t) => t.toJson()).toList(),
      'removed': _removed.toList(),
      'order': _order,
      'exam': exam.toJson(),
      'dailyMs': dailyMs,
      'done': _done.map((key, ids) => MapEntry(key, ids.toList())),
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
      if (failed != _planSaveFailed && !_disposed) {
        _planSaveFailed = failed;
        notifyListeners();
      }
    }
    _writing = false;
  }

  void retrySave() {
    if (_planSaveFailed) _save();
    for (final key in _failedColors.toList()) {
      unawaited(_saveColor(key));
    }
  }

  @override
  void dispose() {
    curriculum.dispose();
    _disposed = true;
    _alarm?.cancel();
    super.dispose();
  }
}
