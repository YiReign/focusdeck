import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'note_images.dart';
import 'session.dart';
import 'study.dart';

class Deck extends ChangeNotifier {
  Deck(this._prefs, {DateTime Function()? clock, NoteImages? images})
      : now = clock ?? DateTime.now,
        images = images ?? NoteImages() {
    today = dateOnly(now());
    final saved = _prefs.getString(_key);
    if (saved == null) {
      exam = Exam.example(today);
      notes = exampleNotes(today);
      _save();
    } else {
      final data = jsonDecode(saved) as Json;
      exam = Exam.fromJson(data['exam'] as Json);
      notes = (data['notes'] as List)
          .map((item) => Mistake.fromJson(item as Json))
          .toList();
      dailyMs.addAll(Map<String, int>.from(data['dailyMs'] as Map));
      for (final entry in (data['done'] as Json).entries) {
        _done[entry.key] = Set<String>.from(entry.value as List);
      }
      // Older snapshots may point at the former settings tab.
      final savedTab = data['tab'] as int;
      tab = savedTab >= 0 && savedTab < tabCount ? savedTab : 0;
      preset = data['preset'] as int;
      freeSubject = data['freeSubject'] as String;
      if (data['session'] != null) {
        session = Session.fromJson(data['session'] as Json);
      }
    }
    refresh();
  }

  static const _key = 'focusdeck.study.v1';
  final SharedPreferences _prefs;
  final NoteImages images;
  final Set<String> _pendingDeletes = {};
  final DateTime Function() now;
  late DateTime today;
  late Exam exam;
  late List<Mistake> notes;
  final Map<String, int> dailyMs = {};
  final Map<String, Set<String>> _done = {};
  Timer? _alarm;
  bool _disposed = false;
  bool saveFailed = false;
  bool _writing = false;
  String? _pending;

  static const tabCount = 4;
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

  List<Mistake> get dueNotes => notes.where((m) => m.isDue(today)).toList()
    ..sort((a, b) => a.due.compareTo(b.due));

  void go(int index) {
    if (session != null || index == tab || index < 0 || index >= tabCount) return;
    tab = index;
    _changed();
  }

  void chooseMinutes(int minutes) {
    preset = minutes;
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
    if (!ids.add(task.id)) ids.remove(task.id);
    _changed();
  }

  String _newId() => DateTime.now().microsecondsSinceEpoch.toString();

  void _insertNote(String subject, String content, String? imagePath) {
    notes.insert(0, Mistake(
      _newId(),
      subject.isEmpty ? '未分类' : subject,
      content.trim(),
      shiftDate(today, 1),
      imagePath: imagePath,
    ));
  }

  void addNote(String subject, String content, {String? imagePath}) {
    if (content.trim().isEmpty && imagePath == null) return;
    _insertNote(subject, content, imagePath);
    _changed();
  }

  void correctText(Mistake note, String text) {
    if (!notes.contains(note) || note.imagePath == null) return;
    note.text = text.trim();
    _changed();
  }

  void removeNote(Mistake note) {
    if (session != null || !notes.remove(note)) return;
    if (note.imagePath != null) _pendingDeletes.add(note.imagePath!);
    _changed();
  }

  void start({StudyTask? task}) {
    if (session != null) return;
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
    final id = run.taskId;
    if (id != null) {
      _done.putIfAbsent(run.startDay, () => <String>{}).add(id);
    }
    run.stage = Stage.note;
  }

  void updateDraft({String? subject, String? text}) {
    final run = session;
    if (run == null || run.stage != Stage.note) return;
    run.draft = text ?? run.draft;
    run.noteSubject = subject ?? run.noteSubject;
    _save();
    if (subject != null) notifyListeners();
  }

  void setDraftImage(String? path) {
    final run = session;
    if (run == null || run.stage != Stage.note || path == run.draftImagePath) return;
    if (run.draftImagePath != null) _pendingDeletes.add(run.draftImagePath!);
    run.draftImagePath = path;
    _save();
  }

  void startRest({required bool saveNote}) {
    final run = session;
    if (run == null || run.stage != Stage.note) return;
    if (saveNote) {
      if (run.draft.trim().isEmpty && run.draftImagePath == null) return;
      _insertNote(run.noteSubject, run.draft, run.draftImagePath);
      run.added = true;
    } else if (run.draftImagePath != null) {
      _pendingDeletes.add(run.draftImagePath!);
    }
    run.draft = '';
    run.draftImagePath = null;
    run.stage = Stage.rest;
    run.sinceMs = now().millisecondsSinceEpoch;
    _changed();
  }

  void openReviews() {
    if (session != null || dueNotes.isEmpty) return;
    final run = Session(
      minutes: 0,
      subject: '',
      startDay: _day,
      reviewOnly: true,
    );
    session = run;
    _queue(run);
    _changed();
  }

  void skipRest() {
    final run = session;
    if (run == null || run.stage != Stage.rest) return;
    _queue(run);
    _changed();
  }

  void _queue(Session run) {
    run.sinceMs = null;
    run.queue = [for (final note in dueNotes) note.id];
    run.stage = run.queue.isEmpty ? Stage.summary : Stage.review;
  }

  void answer({bool? remembered}) {
    final run = session;
    if (run == null || run.stage != Stage.review) return;
    final id = run.queue.removeAt(0);
    if (remembered == null) {
      run.skipped++;
    } else {
      final note = notes.firstWhere((m) => m.id == id);
      note.review(today, remembered: remembered);
      if (remembered) {
        run.remembered++;
      } else {
        run.again++;
      }
    }
    if (run.queue.isEmpty) run.stage = Stage.summary;
    _changed();
  }

  void skipReviews() {
    final run = session;
    if (run == null || run.stage != Stage.review) return;
    run.skipped += run.queue.length;
    run.queue.clear();
    run.stage = Stage.summary;
    _changed();
  }

  void leave() {
    final run = session;
    if (run == null) return;
    // Leaving an unfinished timer banks time without checking off its task.
    if (run.stage == Stage.focus) run.settle(now(), dailyMs);
    if (run.draftImagePath != null) _pendingDeletes.add(run.draftImagePath!);
    if (run.stage == Stage.summary && !run.reviewOnly) tab = 0;
    session = null;
    _changed();
  }

  // Runs at midnight, at timer deadlines and on foregrounding. A restart
  // after a deadline goes directly to the next step, even after days away.
  void refresh() {
    final time = now();
    today = dateOnly(time);
    final run = session;
    if (run != null && run.sinceMs != null && run.remaining(time) == 0) {
      if (run.stage == Stage.focus) {
        _finish(run, time);
      } else if (run.stage == Stage.rest) {
        _queue(run);
      }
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
      'exam': exam.toJson(),
      'notes': notes.map((m) => m.toJson()).toList(),
      'dailyMs': dailyMs,
      'done': _done.map((key, ids) => MapEntry(key, ids.toList())),
      'tab': tab,
      'preset': preset,
      'freeSubject': freeSubject,
      'session': session?.toJson(),
    });
    if (!_writing) unawaited(_flush());
  }

  // Serialize platform writes. Keep only the newest snapshot while typing.
  Future<void> _flush() async {
    _writing = true;
    while (_pending != null) {
      final data = _pending!;
      final deletes = _pendingDeletes.toList();
      _pending = null;
      bool failed;
      try {
        failed = !await _prefs.setString(_key, data);
      } catch (_) {
        failed = true;
      }
      // Only remove files once the snapshot dropping their references is safe.
      if (!failed) {
        for (final path in deletes) {
          if (session?.draftImagePath == path || notes.any((n) => n.imagePath == path)) {
            _pendingDeletes.remove(path);
          } else if (await images.delete(path)) {
            _pendingDeletes.remove(path);
          } else {
            failed = true;
          }
        }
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
