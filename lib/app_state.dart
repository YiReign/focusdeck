import 'package:flutter/foundation.dart';

import 'models.dart';
import 'plan_engine.dart';
import 'storage.dart';

class AppState extends ChangeNotifier {
  AppState({StorageService? storage}) : _storage = storage ?? StorageService();

  static const List<int> reviewIntervals = <int>[1, 3, 7, 14];
  static const int dailyAvailableMinutes = 120;
  static const List<SubjectWeight> subjectWeights = <SubjectWeight>[
    SubjectWeight(name: '语文', weight: 2),
    SubjectWeight(name: '数学', weight: 4),
    SubjectWeight(name: '英语', weight: 3),
    SubjectWeight(name: '物理', weight: 4),
    SubjectWeight(name: '化学', weight: 3),
    SubjectWeight(name: '历史', weight: 2),
    SubjectWeight(name: '政治', weight: 2),
  ];

  final StorageService _storage;
  final PlanEngine _engine = const PlanEngine();

  bool isLoading = true;
  DateTime examDate = DateTime(2027, 6, 20);
  List<StudyTask> tasks = const <StudyTask>[];
  Set<String> completedTaskIds = <String>{};
  List<MistakeEntry> mistakes = <MistakeEntry>[];
  List<DailyRecord> records = <DailyRecord>[];

  DateTime get today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  int get daysUntilExam {
    final remaining = examDate.difference(today).inDays;
    return remaining < 0 ? 0 : remaining;
  }

  Future<void> initialize() async {
    final now = today;
    examDate = await _storage.loadExamDate();
    mistakes = await _storage.loadMistakes(now);
    records = await _storage.loadRecords(now);
    completedTaskIds = await _storage.loadCompletedTaskIds();
    _regeneratePlan();
    isLoading = false;
    notifyListeners();
  }

  Future<void> setExamDate(DateTime date) async {
    examDate = DateTime(date.year, date.month, date.day);
    _regeneratePlan();
    notifyListeners();
    await _storage.saveExamDate(examDate);
  }

  Future<void> toggleTask(StudyTask task, bool done) async {
    if (done) {
      completedTaskIds.add(task.id);
    } else {
      completedTaskIds.remove(task.id);
    }
    _updateTodayRecord();
    notifyListeners();
    await Future.wait(<Future<void>>[
      _storage.saveCompletedTaskIds(completedTaskIds),
      _storage.saveRecords(records),
    ]);
  }

  Future<void> addFocusMinutes(int minutes) async {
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
    notifyListeners();
    await _storage.saveRecords(records);
  }

  Future<void> addMistake({
    required String subject,
    required String summary,
    required String correctIdea,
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
    notifyListeners();
    await _storage.saveMistakes(mistakes);
  }

  Future<void> reviewMistake(MistakeEntry mistake) async {
    final index = mistakes.indexWhere((item) => item.id == mistake.id);
    if (index == -1) {
      return;
    }
    mistakes[index] = mistake.reviewedOn(today, reviewIntervals);
    notifyListeners();
    await _storage.saveMistakes(mistakes);
  }

  void _regeneratePlan() {
    tasks = _engine.generate(
      daysUntilExam: daysUntilExam,
      subjects: subjectWeights,
      dailyMinutes: dailyAvailableMinutes,
      date: today,
    );
    _updateTodayRecord();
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
