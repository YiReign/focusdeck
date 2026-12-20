import 'models.dart';

class PlanEngine {
  const PlanEngine();

  static const Map<String, List<String>> topicBank = <String, List<String>>{
    '语文': <String>['古诗文理解', '现代文阅读', '作文结构', '字词基础'],
    '数学': <String>['二次函数', '几何证明', '方程应用', '统计与概率'],
    '英语': <String>['阅读理解', '核心词汇', '完形填空', '写作句型'],
    '物理': <String>['力与运动', '电路分析', '光学作图', '实验探究'],
    '化学': <String>['化学方程式', '酸碱盐', '实验操作', '物质推断'],
    '历史': <String>['中国近代史', '世界现代史', '时间线梳理', '材料分析'],
    '政治': <String>['法治观念', '国情国策', '时事分析', '材料题表达'],
  };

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
    final weightedSubjects = <SubjectWeight>[];

    for (final subject in subjects) {
      final baseWeight = subject.weight.clamp(1, 5).toInt();
      final effectiveWeight = daysUntilExam <= 30
          ? baseWeight + (baseWeight - 1)
          : baseWeight;
      for (var index = 0; index < effectiveWeight; index++) {
        weightedSubjects.add(subject);
      }
    }

    final baseMinutes = dailyMinutes ~/ taskCount;
    var remainder = dailyMinutes % taskCount;
    final tasks = <StudyTask>[];

    for (var index = 0; index < taskCount; index++) {
      final poolIndex = (rotation + index * 3) % weightedSubjects.length;
      final subject = weightedSubjects[poolIndex];
      final topics = topicBank[subject.name] ?? const <String>['基础复习'];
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
