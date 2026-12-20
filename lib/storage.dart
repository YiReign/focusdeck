import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

class StorageService {
  static const String _settingsKey = 'exam_settings_json';
  static const String _mistakesKey = 'mistakes_json';
  static const String _recordsKey = 'daily_records_json';
  static const String _completedKey = 'completed_task_ids_json';

  Future<SharedPreferences> get _preferences => SharedPreferences.getInstance();

  Future<ExamSettings> loadSettings(DateTime today) async {
    try {
      final value = (await _preferences).getString(_settingsKey);
      if (value == null) {
        return _defaultSettings(today);
      }
      final settings = ExamSettings.fromJson(
        jsonDecode(value) as Map<String, dynamic>,
      );
      if (settings.examName.trim().isEmpty ||
          settings.subjects.isEmpty ||
          settings.dailyMinutes <= 0) {
        return _defaultSettings(today);
      }
      return settings;
    } catch (_) {
      return _defaultSettings(today);
    }
  }

  Future<void> saveSettings(ExamSettings settings) async {
    await (await _preferences).setString(
      _settingsKey,
      jsonEncode(settings.toJson()),
    );
  }

  Future<List<MistakeEntry>> loadMistakes(DateTime today) async {
    try {
      final raw = (await _preferences).getString(_mistakesKey);
      if (raw == null) {
        return _seedMistakes(today);
      }
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((item) => MistakeEntry.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return _seedMistakes(today);
    }
  }

  Future<void> saveMistakes(List<MistakeEntry> mistakes) async {
    final value = jsonEncode(mistakes.map((item) => item.toJson()).toList());
    await (await _preferences).setString(_mistakesKey, value);
  }

  Future<List<DailyRecord>> loadRecords(DateTime today) async {
    try {
      final raw = (await _preferences).getString(_recordsKey);
      if (raw == null) {
        return _seedRecords(today);
      }
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((item) => DailyRecord.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return _seedRecords(today);
    }
  }

  Future<void> saveRecords(List<DailyRecord> records) async {
    final value = jsonEncode(records.map((item) => item.toJson()).toList());
    await (await _preferences).setString(_recordsKey, value);
  }

  Future<Set<String>> loadCompletedTaskIds() async {
    try {
      final raw = (await _preferences).getString(_completedKey);
      if (raw == null) {
        return <String>{};
      }
      return (jsonDecode(raw) as List<dynamic>).cast<String>().toSet();
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> saveCompletedTaskIds(Set<String> ids) async {
    await (await _preferences).setString(_completedKey, jsonEncode(ids.toList()));
  }

  ExamSettings _defaultSettings(DateTime today) {
    final day = DateTime(today.year, today.month, today.day);
    return ExamSettings(
      examName: '期末考试（示例）',
      examDate: day.add(const Duration(days: 21)),
      dailyMinutes: 120,
      subjects: const <SubjectWeight>[
        SubjectWeight(name: '语文', weight: 2),
        SubjectWeight(name: '数学', weight: 4),
        SubjectWeight(name: '英语', weight: 3),
        SubjectWeight(name: '物理', weight: 4),
        SubjectWeight(name: '化学', weight: 3),
        SubjectWeight(name: '历史', weight: 2),
      ],
    );
  }

  List<MistakeEntry> _seedMistakes(DateTime today) {
    final day = DateTime(today.year, today.month, today.day);
    return <MistakeEntry>[
      MistakeEntry(
        id: 'demo-math',
        subject: '数学',
        summary: '示例：二次函数图像顶点判断失误',
        correctIdea: '先配方求顶点式，再结合开口方向判断最值。',
        createdAt: day.subtract(const Duration(days: 2)),
        nextReview: day,
        intervalIndex: 1,
        isDemo: true,
      ),
      MistakeEntry(
        id: 'demo-physics',
        subject: '物理',
        summary: '示例：串并联电路电流关系混淆',
        correctIdea: '先标出节点；并联支路电压相等，干路电流等于支路之和。',
        createdAt: day.subtract(const Duration(days: 1)),
        nextReview: day.add(const Duration(days: 2)),
        intervalIndex: 0,
        isDemo: true,
      ),
    ];
  }

  List<DailyRecord> _seedRecords(DateTime today) {
    const completed = <int>[3, 4, 2, 5, 4, 3];
    const focus = <int>[50, 75, 25, 100, 75, 50];
    return List<DailyRecord>.generate(6, (index) {
      final offset = 6 - index;
      return DailyRecord(
        dateKey: dateKey(today.subtract(Duration(days: offset))),
        plannedTasks: 5,
        completedTasks: completed[index],
        focusMinutes: focus[index],
        isDemo: true,
      );
    });
  }
}
