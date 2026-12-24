import 'dart:math' as math;

import 'study.dart';

enum Stage { focus, rest }

class Session {
  Session({
    required this.minutes,
    required this.subject,
    required this.startDay,
    this.topic = '',
    this.taskId,
  });

  static const breakMs = 5 * Duration.millisecondsPerMinute;

  final int minutes;
  final String subject;
  final String startDay;
  final String topic;
  final String? taskId;

  Stage stage = Stage.focus;
  int workedMs = 0;
  int? sinceMs;

  int get durationMs =>
      stage == Stage.rest ? breakMs : minutes * Duration.millisecondsPerMinute;

  int? get deadlineMs {
    final start = sinceMs;
    if (start == null) return null;
    return start + durationMs - (stage == Stage.focus ? workedMs : 0);
  }

  int remaining(DateTime now) {
    final end = deadlineMs;
    if (end == null) return durationMs - workedMs;
    return math.max(0, end - math.max(sinceMs!, now.millisecondsSinceEpoch));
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
      dailyMs.update(
        dayKey(date),
        (v) => v + next - cursor,
        ifAbsent: () => next - cursor,
      );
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
    'stage': stage.name,
    'workedMs': workedMs,
    'sinceMs': sinceMs,
  };

  factory Session.fromJson(Json json) =>
      Session(
          minutes: json['minutes'] as int,
          subject: json['subject'] as String,
          startDay: json['startDay'] as String,
          topic: json['topic'] as String,
          taskId: json['taskId'] as String?,
        )
        ..stage = Stage.values.byName(json['stage'] as String)
        ..workedMs = json['workedMs'] as int
        ..sinceMs = json['sinceMs'] as int?;
}
