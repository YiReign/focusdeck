import 'dart:math' as math;

import 'study.dart';

enum Stage { focus, note, rest, review, summary }

class Session {
  Session({
    required this.minutes,
    required this.subject,
    required this.startDay,
    this.topic = '',
    this.taskId,
    this.reviewOnly = false,
  }) : noteSubject = subject;

  static const breakMs = 5 * Duration.millisecondsPerMinute;

  final int minutes;
  final String subject;
  final String startDay;
  final String topic;
  final String? taskId;
  final bool reviewOnly;

  Stage stage = Stage.focus;
  int workedMs = 0;
  int? sinceMs;
  String noteSubject;
  String draft = '';
  String? draftImagePath;
  bool added = false;
  List<String> queue = [];
  int remembered = 0;
  int again = 0;
  int skipped = 0;

  int get reviewed => remembered + again;
  int get durationMs => stage == Stage.rest
      ? breakMs
      : minutes * Duration.millisecondsPerMinute;

  int remaining(DateTime now) {
    final start = sinceMs;
    final run = start == null ? 0 : math.max(0, now.millisecondsSinceEpoch - start);
    final previous = stage == Stage.focus ? workedMs : 0;
    return math.max(0, durationMs - previous - run);
  }

  // A running segment is represented by its timestamp until settled once.
  // Split at local midnight so two study days never share a chart column.
  void settle(DateTime now, Map<String, int> dailyMs) {
    final start = sinceMs;
    if (stage != Stage.focus || start == null) return;
    final elapsed = durationMs - workedMs - remaining(now);
    final end = start + elapsed;
    var cursor = start;
    while (cursor < end) {
      final date = DateTime.fromMillisecondsSinceEpoch(cursor);
      final next = math.min(end, shiftDate(date, 1).millisecondsSinceEpoch);
      dailyMs.update(dayKey(date), (v) => v + next - cursor,
          ifAbsent: () => next - cursor);
      cursor = next;
    }
    workedMs += elapsed;
    sinceMs = null;
  }

  Json toJson() => {
        'minutes': minutes,
        'subject': subject,
        'startDay': startDay,
        'topic': topic,
        'taskId': taskId,
        'reviewOnly': reviewOnly,
        'stage': stage.name,
        'workedMs': workedMs,
        'sinceMs': sinceMs,
        'noteSubject': noteSubject,
        'draft': draft,
        if (draftImagePath != null) 'draftImagePath': draftImagePath,
        'added': added,
        'queue': queue,
        'remembered': remembered,
        'again': again,
        'skipped': skipped,
      };

  factory Session.fromJson(Json json) => Session(
        minutes: json['minutes'] as int,
        subject: json['subject'] as String,
        startDay: json['startDay'] as String,
        topic: json['topic'] as String,
        taskId: json['taskId'] as String?,
        reviewOnly: json['reviewOnly'] as bool,
      )
        ..stage = Stage.values.byName(json['stage'] as String)
        ..workedMs = json['workedMs'] as int
        ..sinceMs = json['sinceMs'] as int?
        ..noteSubject = json['noteSubject'] as String
        ..draft = json['draft'] as String
        ..draftImagePath = json['draftImagePath'] as String?
        ..added = json['added'] as bool
        ..queue = List<String>.from(json['queue'] as List)
        ..remembered = json['remembered'] as int
        ..again = json['again'] as int
        ..skipped = json['skipped'] as int;
}
