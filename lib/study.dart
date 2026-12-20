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

class Subject {
  const Subject(this.id, this.name, this.weight);

  final String id;
  final String name;
  final int weight;

  Json toJson() => {'id': id, 'name': name, 'weight': weight};

  factory Subject.fromJson(Json json) => Subject(
        json['id'] as String,
        json['name'] as String,
        json['weight'] as int,
      );
}

class Exam {
  Exam(this.name, this.date, this.minutes, this.subjects);

  String name;
  DateTime date;
  int minutes;
  final List<Subject> subjects;

  factory Exam.example(DateTime today) => Exam(
        '期末考试',
        shiftDate(today, 21),
        90,
        [
          const Subject('math', '数学', 5),
          const Subject('english', '英语', 4),
          const Subject('chinese', '语文', 3),
          const Subject('physics', '物理', 3),
        ],
      );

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
  const StudyTask(this.id, this.subject, this.topic, this.minutes);

  final String id;
  final String subject;
  final String topic;
  final int minutes;
}

const _topics = {
  '数学': ['函数图像与性质', '几何辅助线', '方程与实际问题', '概率与统计'],
  '英语': ['阅读细节定位', '易混词辨析', '时态与语态', '写作句型替换'],
  '语文': ['古诗文默写', '阅读主旨归纳', '文言实词整理', '作文素材提炼'],
  '物理': ['受力分析', '电路图与计算', '实验数据处理', '能量转化'],
  '化学': ['方程式配平', '实验现象辨析', '物质分类', '溶液浓度计算'],
  '生物': ['细胞结构', '遗传规律', '实验对照设计', '生态系统'],
  '历史': ['事件时间线', '史料关键信息', '历史事件因果', '相近概念辨析'],
  '地理': ['地图判读', '气候图分析', '区域特征比较', '区位因素归纳'],
};

String _topic(String name, int days, int index) {
  if (days <= 0) return ['要点速览', '整理易忘知识点'][index % 2];
  if (days <= 3) {
    return ['重做近期错题', '闭卷回忆核心要点', '核对易错细节'][index % 3];
  }
  if (days <= 7) {
    return ['限时练习与订正', '模拟题失分分析', '重练薄弱题型'][index % 3];
  }
  final pool = _topics[name] ??
      const ['梳理核心概念', '独立重做例题', '回忆章节要点', '练习薄弱题型'];
  return pool[index % pool.length];
}

List<StudyTask> makePlan(Exam exam, DateTime day) {
  if (exam.minutes < 1 || exam.subjects.isEmpty) return [];
  final days = daysBetween(day, exam.date);
  final subjects = [...exam.subjects];
  // On short days rotate the subjects. Heavier subjects occupy more slots
  // in the rotation so even a one-block budget covers every subject in time.
  final capacity = math.max(1, exam.minutes ~/ (days <= 7 ? 10 : 15));
  if (capacity < subjects.length) {
    // Space each subject's turns across the cycle, instead of grouping
    // all five turns of a weight-five subject on consecutive days.
    final slots = [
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
  final rounds = [for (final m in minutes) (m / block).ceil()];
  final tasks = <StudyTask>[];
  for (var round = 0; round < rounds[order.first]; round++) {
    for (final index in order) {
      final count = rounds[index];
      if (round >= count) continue;
      final subject = subjects[index];
      final length = minutes[index] ~/ count;
      final extra = round < minutes[index] % count ? 1 : 0;
      final seed = subject.id.codeUnits.fold<int>(0, (a, b) => a + b);
      final topic = _topic(subject.name, days, days.abs() + round + seed);
      tasks.add(StudyTask(
        '${subject.id}/$round/$topic',
        subject.name,
        topic,
        length + extra,
      ));
    }
  }
  return tasks;
}

class Mistake {
  Mistake(this.id, this.subject, this.text, this.due, {this.level = 0, this.imagePath});

  static const intervals = [1, 3, 7, 14];
  final String id;
  final String subject;
  String text;
  final String? imagePath;
  DateTime due;
  int level;

  int get interval => intervals[level];
  int get nextInterval => intervals[math.min(level + 1, intervals.length - 1)];

  bool isDue(DateTime day) => daysBetween(day, due) <= 0;

  void review(DateTime day, {required bool remembered}) {
    level = remembered ? math.min(level + 1, intervals.length - 1) : 0;
    due = shiftDate(day, interval);
  }

  Json toJson() => {
        'id': id,
        'subject': subject,
        'text': text,
        if (imagePath != null) 'imagePath': imagePath,
        'due': dayKey(due),
        'level': level,
      };

  factory Mistake.fromJson(Json json) => Mistake(
        json['id'] as String,
        json['subject'] as String,
        json['text'] as String,
        DateTime.parse(json['due'] as String),
        level: json['level'] as int,
        imagePath: json['imagePath'] as String?,
      );
}

List<Mistake> exampleNotes(DateTime day) => [
      Mistake('a', '数学', '解不等式时，两边同乘负数，忘记改变不等号方向。', day),
      Mistake('b', '英语', '区分 since 和 for，前者接时间点，后者接一段时间。', day,
          level: 1),
      Mistake('c', '物理', '读电流表示数前，先看量程，再确定每小格代表多少安。', shiftDate(day, 1)),
    ];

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
