import 'models.dart';

class PlanEngine {
  const PlanEngine();

  static const Map<String, List<String>> topicBank = <String, List<String>>{
    '语文': <String>['古诗文理解', '现代文阅读', '作文结构', '字词基础'],
    '数学': <String>['二次函数', '几何证明', '方程应用', '统计与概率'],
    '英语': <String>['阅读理解', '核心词汇', '完形填空', '写作句型'],
    '物理': <String>['力与运动', '电路分析', '光学作图', '实验探究'],
    '化学': <String>['化学方程式', '酸碱盐', '实验操作', '物质推断'],
    '生物': <String>['细胞与生命', '遗传与变异', '生态系统', '实验观察'],
    '历史': <String>['中国近代史', '世界现代史', '时间线梳理', '材料分析'],
    '地理': <String>['地图判读', '自然地理', '区域地理', '图表分析'],
    '政治': <String>['法治观念', '国情国策', '时事分析', '材料题表达'],
  };

  static const List<String> genericTopics = <String>[
    '重点章节复习',
    '习题练习',
    '错题回看',
  ];

  List<StudyTask> generate({
    required int daysUntilExam,
    required List<SubjectWeight> subjects,
    required int dailyMinutes,
    required DateTime date,
  }) {
    if (subjects.isEmpty || dailyMinutes <= 0) {
      return const <StudyTask>[];
    }

    final taskCount = (dailyMinutes / (daysUntilExam <= 30 ? 20 : 25))
        .round()
        .clamp(1, 7)
        .toInt();
    final rotation = date.difference(DateTime(date.year)).inDays;
    final rotatedSubjects = List<SubjectWeight>.generate(
      subjects.length,
      (index) => subjects[(rotation + index) % subjects.length],
    );
    final weights = rotatedSubjects
        .map((subject) {
          final base = subject.weight.clamp(1, 5).toInt();
          return daysUntilExam <= 30 ? base + (base - 1) : base;
        })
        .toList();
    final scores = List<int>.filled(rotatedSubjects.length, 0);
    final totalWeight = weights.fold<int>(0, (sum, weight) => sum + weight);

    final baseMinutes = dailyMinutes ~/ taskCount;
    var remainder = dailyMinutes % taskCount;
    final tasks = <StudyTask>[];

    for (var index = 0; index < taskCount; index++) {
      for (var subjectIndex = 0;
          subjectIndex < rotatedSubjects.length;
          subjectIndex++) {
        scores[subjectIndex] += weights[subjectIndex];
      }
      var selectedIndex = 0;
      for (var subjectIndex = 1;
          subjectIndex < rotatedSubjects.length;
          subjectIndex++) {
        if (scores[subjectIndex] > scores[selectedIndex]) {
          selectedIndex = subjectIndex;
        }
      }
      scores[selectedIndex] -= totalWeight;
      final subject = rotatedSubjects[selectedIndex];
      final topics = topicBank[subject.name] ?? genericTopics;
      final topicIndex = (rotation + index) % topics.length;
      final minutes = baseMinutes + (remainder > 0 ? 1 : 0);
      if (remainder > 0) {
        remainder--;
      }
      tasks.add(
        StudyTask(
          id: '${dateKey(date)}-${subject.name}-$index',
          subject: subject.name,
          topic: topics[topicIndex],
          minutes: minutes,
        ),
      );
    }
    return tasks;
  }
}
