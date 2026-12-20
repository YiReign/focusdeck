import 'package:flutter/foundation.dart';

import 'models.dart';
import 'plan_engine.dart';
import 'storage.dart';

enum FocusFlowPhase { idle, focus, record, breakTime, review, done }

class AppState extends ChangeNotifier {
  AppState({StorageService? storage}) : _storage = storage ?? StorageService();

  static const List<int> reviewIntervals = <int>[1, 3, 7, 14];

  final StorageService _storage;
  final PlanEngine _engine = const PlanEngine();

  bool isLoading = true;
  String examName = '期末考试（示例）';
  DateTime examDate = DateTime.now();
  int dailyMinutes = 120;
  List<SubjectWeight> subjects = const <SubjectWeight>[];
  List<StudyTask> tasks = const <StudyTask>[];
  Set<String> completedTaskIds = <String>{};
  List<MistakeEntry> mistakes = <MistakeEntry>[];
  List<DailyRecord> records = <DailyRecord>[];

  String? selectedTaskId;
  FocusFlowPhase flowPhase = FocusFlowPhase.idle;
  int focusDurationMinutes = 25;
  int breakDurationMinutes = 5;
  int flowFocusMinutes = 0;
  int flowMistakesRecorded = 0;
  int flowMistakesReviewed = 0;
  bool flowHadNoDueMistakes = false;

  DateTime get today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  int get daysUntilExam {
    final remaining = examDate.difference(today).inDays;
    return remaining < 0 ? 0 : remaining;
  }

  StudyTask? get selectedTask {
    for (final task in tasks) {
      if (task.id == selectedTaskId) {
        return task;
      }
    }
    return null;
  }

  List<MistakeEntry> get dueMistakes {
    final due = mistakes
        .where((mistake) => !mistake.nextReview.isAfter(today))
        .toList()
      ..sort((a, b) => a.nextReview.compareTo(b.nextReview));
    return due;
  }

  MistakeEntry? get currentDueMistake =>
      dueMistakes.isEmpty ? null : dueMistakes.first;

  Future<void> initialize() async {
    final now = today;
    final settings = await _storage.loadSettings(now);
    examName = settings.examName;
    examDate = DateTime(
      settings.examDate.year,
      settings.examDate.month,
      settings.examDate.day,
    );
    dailyMinutes = settings.dailyMinutes;
    subjects = List<SubjectWeight>.of(settings.subjects);
    mistakes = await _storage.loadMistakes(now);
    records = await _storage.loadRecords(now);
    completedTaskIds = await _storage.loadCompletedTaskIds();
    _regeneratePlan();
    isLoading = false;
    notifyListeners();
  }

  Future<void> updateSettings({
    required String name,
    required DateTime date,
    required int minutes,
    required List<SubjectWeight> subjectWeights,
  }) async {
    final todayPrefix = '${dateKey(today)}-';
    completedTaskIds.removeWhere((id) => id.startsWith(todayPrefix));
    examName = name.trim();
    examDate = DateTime(date.year, date.month, date.day);
    dailyMinutes = minutes;
    subjects = List<SubjectWeight>.of(subjectWeights);
    exitFocusFlow(notify: false);
    _regeneratePlan();
    notifyListeners();
    await Future.wait(<Future<void>>[
      _storage.saveSettings(
        ExamSettings(
          examName: examName,
          examDate: examDate,
          dailyMinutes: dailyMinutes,
          subjects: subjects,
        ),
      ),
      _storage.saveCompletedTaskIds(completedTaskIds),
      _storage.saveRecords(records),
    ]);
  }

  Future<void> toggleTask(StudyTask task, bool done) async {
    if (done) {
      completedTaskIds.add(task.id);
    } else {
      completedTaskIds.remove(task.id);
    }
    _updateTodayRecord();
    notifyListeners();
    await _saveTaskProgress();
  }

  void selectFocusTask(StudyTask task) {
    selectedTaskId = task.id;
    focusDurationMinutes = task.minutes.clamp(1, 50).toInt();
    notifyListeners();
  }

  void beginFocusFlow(StudyTask task) {
    selectedTaskId = task.id;
    focusDurationMinutes = task.minutes.clamp(1, 50).toInt();
    flowPhase = FocusFlowPhase.focus;
    flowFocusMinutes = 0;
    flowMistakesRecorded = 0;
    flowMistakesReviewed = 0;
    flowHadNoDueMistakes = false;
    notifyListeners();
  }

  void startSelectedFocusFlow() {
    if (selectedTask == null) {
      return;
    }
    flowPhase = FocusFlowPhase.focus;
    flowFocusMinutes = 0;
    flowMistakesRecorded = 0;
    flowMistakesReviewed = 0;
    flowHadNoDueMistakes = false;
    notifyListeners();
  }

  void setFocusDuration(int minutes) {
    focusDurationMinutes = minutes.clamp(1, 50).toInt();
    notifyListeners();
  }

  void setBreakDuration(int minutes) {
    breakDurationMinutes = minutes.clamp(1, 15).toInt();
    notifyListeners();
  }

  Future<void> finishFocus(int minutes) async {
    if (flowPhase != FocusFlowPhase.focus) {
      return;
    }
    final recordedMinutes = minutes < 0 ? 0 : minutes;
    flowFocusMinutes += recordedMinutes;
    _addFocusMinutesToRecord(recordedMinutes);
    flowPhase = FocusFlowPhase.record;
    notifyListeners();
    await _storage.saveRecords(records);
  }

  Future<void> saveFlowMistake({
    required String summary,
    required String correctIdea,
  }) async {
    final task = selectedTask;
    if (task == null) {
      return;
    }
    await addMistake(
      subject: task.subject,
      summary: summary,
      correctIdea: correctIdea,
      notify: false,
    );
    flowMistakesRecorded++;
    beginBreak();
  }

  void beginBreak() {
    flowPhase = FocusFlowPhase.breakTime;
    notifyListeners();
  }

  Future<void> beginReviewQueue() async {
    if (dueMistakes.isEmpty) {
      flowHadNoDueMistakes = true;
      await _finishFlow();
      return;
    }
    flowPhase = FocusFlowPhase.review;
    notifyListeners();
  }

  Future<void> rememberCurrentMistake() async {
    final mistake = currentDueMistake;
    if (mistake == null) {
      await _finishFlow();
      return;
    }
    await reviewMistake(mistake, notify: false);
    flowMistakesReviewed++;
    if (dueMistakes.isEmpty) {
      await _finishFlow();
    } else {
      notifyListeners();
    }
  }

  Future<void> retryCurrentMistakeTomorrow() async {
    final mistake = currentDueMistake;
    if (mistake == null) {
      await _finishFlow();
      return;
    }
    final index = mistakes.indexWhere((item) => item.id == mistake.id);
    if (index != -1) {
      mistakes[index] = mistake.retryTomorrow(today);
      flowMistakesReviewed++;
      await _storage.saveMistakes(mistakes);
    }
    if (dueMistakes.isEmpty) {
      await _finishFlow();
    } else {
      notifyListeners();
    }
  }

  Future<void> skipReviewQueue() => _finishFlow();

  void exitFocusFlow({bool notify = true}) {
    selectedTaskId = null;
    flowPhase = FocusFlowPhase.idle;
    flowFocusMinutes = 0;
    flowMistakesRecorded = 0;
    flowMistakesReviewed = 0;
    flowHadNoDueMistakes = false;
    if (notify) {
      notifyListeners();
    }
  }

  Future<void> exitFocusAndRecord(int minutes) async {
    if (flowPhase == FocusFlowPhase.focus && minutes > 0) {
      _addFocusMinutesToRecord(minutes);
    }
    exitFocusFlow();
    if (minutes > 0) {
      await _storage.saveRecords(records);
    }
  }

  Future<void> addMistake({
    required String subject,
    required String summary,
    required String correctIdea,
    bool notify = true,
  }) async {
    final now = DateTime.now();
    mistakes = <MistakeEntry>[
      MistakeEntry(
        id: 'mistake-${now.microsecondsSinceEpoch}',
        subject: subject,
        summary: summary,
        correctIdea: correctIdea,
        createdAt: now,
        nextReview: today.add(Duration(days: reviewIntervals.first)),
        intervalIndex: 0,
      ),
      ...mistakes,
    ];
    if (notify) {
      notifyListeners();
    }
    await _storage.saveMistakes(mistakes);
  }

  Future<void> reviewMistake(
    MistakeEntry mistake, {
    bool notify = true,
  }) async {
    final index = mistakes.indexWhere((item) => item.id == mistake.id);
    if (index == -1) {
      return;
    }
    mistakes[index] = mistake.reviewedOn(today, reviewIntervals);
    if (notify) {
      notifyListeners();
    }
    await _storage.saveMistakes(mistakes);
  }

  Future<void> _finishFlow() async {
    final task = selectedTask;
    if (task != null) {
      completedTaskIds.add(task.id);
      _updateTodayRecord();
    }
    flowPhase = FocusFlowPhase.done;
    notifyListeners();
    await _saveTaskProgress();
  }

  void _addFocusMinutesToRecord(int minutes) {
    if (minutes <= 0) {
      return;
    }
    final index = _todayRecordIndex();
    if (index == -1) {
      records.add(
        DailyRecord(
          dateKey: dateKey(today),
          plannedTasks: tasks.length,
          completedTasks: _todayCompletedCount,
          focusMinutes: minutes,
        ),
      );
    } else {
      final record = records[index];
      records[index] = record.copyWith(
        focusMinutes: record.focusMinutes + minutes,
        isDemo: false,
      );
    }
  }

  void _regeneratePlan() {
    tasks = _engine.generate(
      daysUntilExam: daysUntilExam,
      subjects: subjects,
      dailyMinutes: dailyMinutes,
      date: today,
    );
    _updateTodayRecord();
  }

  Future<void> _saveTaskProgress() async {
    await Future.wait(<Future<void>>[
      _storage.saveCompletedTaskIds(completedTaskIds),
      _storage.saveRecords(records),
    ]);
  }

  int get _todayCompletedCount =>
      tasks.where((task) => completedTaskIds.contains(task.id)).length;

  int _todayRecordIndex() =>
      records.indexWhere((record) => record.dateKey == dateKey(today));

  void _updateTodayRecord() {
    final index = _todayRecordIndex();
    final existingFocus = index == -1 ? 0 : records[index].focusMinutes;
    final updated = DailyRecord(
      dateKey: dateKey(today),
      plannedTasks: tasks.length,
      completedTasks: _todayCompletedCount,
      focusMinutes: existingFocus,
    );
    if (index == -1) {
      records.add(updated);
    } else {
      records[index] = updated;
    }
  }
}
