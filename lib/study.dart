import 'dart:math' as math;

DateTime dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

DateTime shiftDate(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

String two(int value) => value.toString().padLeft(2, '0');

String dayKey(DateTime date) =>
    '${date.year}-${two(date.month)}-${two(date.day)}';

// Compare calendar dates, including days with a daylight-saving transition.
int daysBetween(DateTime from, DateTime to) {
  DateTime utcDay(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  return utcDay(to).difference(utcDay(from)).inDays;
}

typedef Json = Map<String, dynamic>;

class Chapter {
  Chapter(this.id, this.title, {this.done = false});
  final String id;
  String title;
  bool done;
  Json toJson() => {'id': id, 'title': title, 'done': done};
  factory Chapter.fromJson(Json data) =>
      Chapter(data['id'], data['title'], done: data['done']);
}

class Subject {
  const Subject(this.id, this.name, this.weight, {this.chapters = const []});

  final String id;
  final String name;
  final int weight;
  final List<Chapter> chapters;

  int get completedChapters => chapters.where((c) => c.done).length;
  double get coverage =>
      chapters.isEmpty ? 0 : completedChapters / chapters.length;

  Json toJson() => {
    'id': id,
    'name': name,
    'weight': weight,
    'chapters': chapters.map((c) => c.toJson()).toList(),
  };

  factory Subject.fromJson(Json json) => Subject(
    json['id'] as String,
    json['name'] as String,
    json['weight'] as int,
    chapters: [
      for (final item in json['chapters'] ?? []) Chapter.fromJson(item),
    ],
  );
}

class Exam {
  Exam(this.name, this.date, this.minutes, this.subjects);

  String name;
  DateTime date;
  int minutes;
  final List<Subject> subjects;

  factory Exam.example(DateTime today) =>
      Exam('Final exam', shiftDate(today, 21), 90, []);

  Json toJson() => {
    'name': name,
    'date': dayKey(date),
    'minutes': minutes,
    'subjects': subjects.map((s) => s.toJson()).toList(),
  };

  factory Exam.fromJson(Json json) => Exam(
    json['name'] as String,
    DateTime.parse(json['date'] as String),
    json['minutes'] as int,
    (json['subjects'] as List)
        .map((item) => Subject.fromJson(item as Json))
        .toList(),
  );
}

class StudyTask {
  const StudyTask(
    this.id,
    this.subject,
    this.topic,
    this.minutes, {
    this.subjectId,
    this.chapterId,
    this.manual = false,
    this.carriedOver = false,
  });

  final String id;
  final String subject;
  final String topic;
  final int minutes;
  final String? subjectId;
  final String? chapterId;
  final bool manual;
  final bool carriedOver;

  StudyTask copyWith({
    String? topic,
    int? minutes,
    Subject? subject,
    bool clearSubject = false,
    bool? carriedOver,
  }) => StudyTask(
    id,
    clearSubject ? '' : subject?.name ?? this.subject,
    topic ?? this.topic,
    minutes ?? this.minutes,
    subjectId: clearSubject ? null : subject?.id ?? subjectId,
    chapterId: chapterId,
    manual: manual,
    carriedOver: carriedOver ?? this.carriedOver,
  );

  // Automatic IDs are subject/pass/chapter. The chapter itself can contain
  // a slash (course instance). Older edits stored the link only in the ID.
  static String? chapterFromId(String id) {
    final parts = id.split('/');
    if (parts.length < 3) return null;
    final chapter = parts.skip(2).join('/');
    return chapter == 'general' ? null : chapter;
  }

  Json toJson() => {
    'id': id,
    'subject': subject,
    'topic': topic,
    'minutes': minutes,
    'subjectId': subjectId,
    'chapterId': chapterId,
    'manual': manual,
    'carriedOver': carriedOver,
  };
  factory StudyTask.fromJson(Json j) => StudyTask(
    j['id'],
    j['subject'],
    j['topic'],
    j['minutes'],
    subjectId: j['subjectId'],
    chapterId: j['chapterId'] ?? chapterFromId(j['id']),
    // Older manual IDs were timestamps. Auto IDs include a subject/pass.
    manual: j['manual'] ?? !(j['id'] as String).contains('/'),
    carriedOver: j['carriedOver'] ?? false,
  );
}

extension PlanMinutes on Iterable<StudyTask> {
  int get plannedMinutes => fold(0, (sum, task) => sum + task.minutes);
  int overBudgetMinutes(int budget) => math.max(0, plannedMinutes - budget);
}

// Each subject's scheduled chapters are kept in least-recently-used order.
// New chapters come first, even if weights, block sizes or completion change.
class ChapterRotation {
  ChapterRotation([Json saved = const {}])
    : _seen = saved.map((id, ids) => MapEntry(id, Set<String>.from(ids)));

  final Map<String, Set<String>> _seen;

  Json toJson() => _seen.map((id, ids) => MapEntry(id, ids.toList()));

  void record(Iterable<StudyTask> tasks) {
    for (final task in tasks) {
      final id = task.chapterId;
      final subjectId = task.subjectId;
      if (id == null || subjectId == null) continue;
      _seen.putIfAbsent(subjectId, () => <String>{})
        ..remove(id)
        ..add(id);
    }
  }

  List<Chapter> pending(Subject subject, bool Function(Chapter) include) {
    final remaining = {
      for (final c in subject.chapters)
        if (include(c)) c.id: c,
    };
    final review = [
      for (final id in _seen[subject.id] ?? const <String>{})
        if (remaining.remove(id) case final chapter?) chapter,
    ];
    return [...remaining.values, ...review];
  }
}

List<StudyTask> makePlan(
  Exam exam,
  DateTime day, {
  bool chinese = true,
  DateTime? start,
  ChapterRotation? rotation,
  Set<String> completed = const {},
}) {
  if (exam.minutes < 1 || exam.subjects.isEmpty) return [];
  // Standalone projections replay actual daily allocations. The live deck
  // supplies its saved rotation so rebuilding Today never advances it.
  final history = rotation ?? ChapterRotation();
  if (start != null && rotation == null) {
    final end = dateOnly(day);
    for (var d = dateOnly(start); d.isBefore(end); d = shiftDate(d, 1)) {
      history.record(_planDay(exam, d, history));
    }
  }
  return _planDay(exam, day, history, chinese: chinese, completed: completed);
}

List<StudyTask> _planDay(
  Exam exam,
  DateTime day,
  ChapterRotation history, {
  bool chinese = true,
  Set<String> completed = const {},
}) {
  // Keep today's checked slots when the user also finishes a chapter.
  // Otherwise rebuilding would replace completed work with fresh tasks.
  final checked = completed
      .map(StudyTask.chapterFromId)
      .whereType<String>()
      .toSet();
  bool include(Chapter c) => !c.done || checked.contains(c.id);
  final days = daysBetween(day, exam.date);
  final subjects = exam.subjects
      .where((s) => s.chapters.isEmpty || s.chapters.any(include))
      .toList();
  if (subjects.isEmpty) return [];
  // On short days rotate the subjects. Heavier subjects occupy more slots
  // in the rotation so even a one-block budget covers every subject in time.
  final capacity = math.max(1, exam.minutes ~/ (days <= 7 ? 10 : 15));
  if (capacity < subjects.length) {
    // Space each subject's turns across the cycle, instead of grouping
    // all five turns of a weight-five subject on consecutive days.
    final slots =
        [
          for (var s = 0; s < subjects.length; s++)
            for (var i = 0; i < subjects[s].weight; i++)
              (index: s, position: (i + 0.5) / subjects[s].weight),
        ]..sort((a, b) {
          final cmp = a.position.compareTo(b.position);
          return cmp != 0 ? cmp : a.index.compareTo(b.index);
        });
    final offset = daysBetween(DateTime(2020), day) % slots.length;
    final chosen = <Subject>{};
    for (var i = 0; i < slots.length && chosen.length < capacity; i++) {
      chosen.add(subjects[slots[(offset + i) % slots.length].index]);
    }
    subjects.retainWhere(chosen.contains);
  }

  // Largest remainders keep the total exact, even with uneven weights.
  final total = subjects.fold<int>(0, (sum, s) => sum + s.weight);
  final shares = [for (final s in subjects) exam.minutes * s.weight];
  final minutes = [for (final share in shares) share ~/ total];
  final order = List.generate(subjects.length, (i) => i)
    ..sort((a, b) {
      final cmp = (shares[b] % total).compareTo(shares[a] % total);
      return cmp != 0 ? cmp : a.compareTo(b);
    });
  final left = exam.minutes - minutes.fold<int>(0, (a, b) => a + b);
  for (var i = 0; i < left; i++) {
    minutes[order[i]]++;
  }
  order.sort((a, b) {
    final cmp = minutes[b].compareTo(minutes[a]);
    return cmp != 0 ? cmp : a.compareTo(b);
  });

  // Near the exam use shorter rounds. Interleave rounds across subjects.
  final block = days <= 3 ? 20 : (days <= 7 ? 30 : 45);
  // Spread outstanding chapters over the remaining days when time allows.
  final pending = [for (final s in subjects) history.pending(s, include)];
  final rounds = [
    for (final (i, m) in minutes.indexed)
      math.max(
        (m / block).ceil(),
        math.min(m, (pending[i].length / math.max(1, days)).ceil()),
      ),
  ];
  final tasks = <StudyTask>[];
  for (var round = 0; round < rounds.reduce(math.max); round++) {
    for (final index in order) {
      final count = rounds[index];
      if (round >= count) continue;
      final subject = subjects[index];
      final length = minutes[index] ~/ count;
      final extra = round < minutes[index] % count ? 1 : 0;
      final chapters = pending[index];
      final chapter = chapters.isEmpty
          ? null
          : chapters[round % chapters.length];
      // Identify each pass over a chapter independently of its current
      // position, so completing another chapter cannot move a checkmark.
      final pass = chapters.isEmpty ? round : round ~/ chapters.length;
      final id = '${subject.id}/$pass/${chapter?.id ?? 'general'}';
      if (chapter?.done == true && !completed.contains(id)) continue;
      final topic = chapter?.title ?? (chinese ? '要点复习' : 'Review key ideas');
      tasks.add(
        StudyTask(
          id,
          subject.name,
          topic,
          length + extra,
          subjectId: subject.id,
          chapterId: chapter?.id,
        ),
      );
    }
  }
  return tasks;
}

int streakDays(DateTime today, bool Function(String key) active) {
  var date = today;
  if (!active(dayKey(date))) date = shiftDate(date, -1);
  var count = 0;
  while (active(dayKey(date))) {
    count++;
    date = shiftDate(date, -1);
  }
  return count;
}
