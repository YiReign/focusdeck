class SubjectWeight {
  const SubjectWeight({required this.name, required this.weight});

  final String name;
  final int weight;

  Map<String, Object> toJson() => <String, Object>{
        'name': name,
        'weight': weight,
      };

  factory SubjectWeight.fromJson(Map<String, dynamic> json) {
    return SubjectWeight(
      name: json['name'] as String,
      weight: (json['weight'] as int).clamp(1, 5).toInt(),
    );
  }
}

class ExamSettings {
  const ExamSettings({
    required this.examName,
    required this.examDate,
    required this.dailyMinutes,
    required this.subjects,
  });

  final String examName;
  final DateTime examDate;
  final int dailyMinutes;
  final List<SubjectWeight> subjects;

  Map<String, Object> toJson() => <String, Object>{
        'examName': examName,
        'examDate': examDate.toIso8601String(),
        'dailyMinutes': dailyMinutes,
        'subjects': subjects.map((subject) => subject.toJson()).toList(),
      };

  factory ExamSettings.fromJson(Map<String, dynamic> json) {
    return ExamSettings(
      examName: json['examName'] as String,
      examDate: DateTime.parse(json['examDate'] as String),
      dailyMinutes: json['dailyMinutes'] as int,
      subjects: (json['subjects'] as List<dynamic>)
          .map(
            (item) =>
                SubjectWeight.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}

class StudyTask {
  const StudyTask({
    required this.id,
    required this.subject,
    required this.topic,
    required this.minutes,
  });

  final String id;
  final String subject;
  final String topic;
  final int minutes;

  String get label => '$subject · $topic';
}

class MistakeEntry {
  const MistakeEntry({
    required this.id,
    required this.subject,
    required this.summary,
    required this.correctIdea,
    required this.createdAt,
    required this.nextReview,
    required this.intervalIndex,
    this.isDemo = false,
  });

  final String id;
  final String subject;
  final String summary;
  final String correctIdea;
  final DateTime createdAt;
  final DateTime nextReview;
  final int intervalIndex;
  final bool isDemo;

  Map<String, Object> toJson() => <String, Object>{
        'id': id,
        'subject': subject,
        'summary': summary,
        'correctIdea': correctIdea,
        'createdAt': createdAt.toIso8601String(),
        'nextReview': nextReview.toIso8601String(),
        'intervalIndex': intervalIndex,
        'isDemo': isDemo,
      };

  factory MistakeEntry.fromJson(Map<String, dynamic> json) {
    return MistakeEntry(
      id: json['id'] as String,
      subject: json['subject'] as String,
      summary: json['summary'] as String,
      correctIdea: json['correctIdea'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      nextReview: DateTime.parse(json['nextReview'] as String),
      intervalIndex: json['intervalIndex'] as int,
      isDemo: json['isDemo'] as bool? ?? false,
    );
  }

  MistakeEntry reviewedOn(DateTime date, List<int> intervals) {
    final nextIndex = intervalIndex < intervals.length - 1
        ? intervalIndex + 1
        : intervals.length - 1;
    return MistakeEntry(
      id: id,
      subject: subject,
      summary: summary,
      correctIdea: correctIdea,
      createdAt: createdAt,
      nextReview: DateTime(date.year, date.month, date.day)
          .add(Duration(days: intervals[nextIndex])),
      intervalIndex: nextIndex,
      isDemo: isDemo,
    );
  }

  MistakeEntry retryTomorrow(DateTime date) {
    return MistakeEntry(
      id: id,
      subject: subject,
      summary: summary,
      correctIdea: correctIdea,
      createdAt: createdAt,
      nextReview: DateTime(date.year, date.month, date.day)
          .add(const Duration(days: 1)),
      intervalIndex: 0,
      isDemo: isDemo,
    );
  }
}

class DailyRecord {
  const DailyRecord({
    required this.dateKey,
    required this.plannedTasks,
    required this.completedTasks,
    required this.focusMinutes,
    this.isDemo = false,
  });

  final String dateKey;
  final int plannedTasks;
  final int completedTasks;
  final int focusMinutes;
  final bool isDemo;

  Map<String, Object> toJson() => <String, Object>{
        'dateKey': dateKey,
        'plannedTasks': plannedTasks,
        'completedTasks': completedTasks,
        'focusMinutes': focusMinutes,
        'isDemo': isDemo,
      };

  factory DailyRecord.fromJson(Map<String, dynamic> json) {
    return DailyRecord(
      dateKey: json['dateKey'] as String,
      plannedTasks: json['plannedTasks'] as int,
      completedTasks: json['completedTasks'] as int,
      focusMinutes: json['focusMinutes'] as int,
      isDemo: json['isDemo'] as bool? ?? false,
    );
  }

  DailyRecord copyWith({
    int? plannedTasks,
    int? completedTasks,
    int? focusMinutes,
    bool? isDemo,
  }) {
    return DailyRecord(
      dateKey: dateKey,
      plannedTasks: plannedTasks ?? this.plannedTasks,
      completedTasks: completedTasks ?? this.completedTasks,
      focusMinutes: focusMinutes ?? this.focusMinutes,
      isDemo: isDemo ?? this.isDemo,
    );
  }
}

String dateKey(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}
