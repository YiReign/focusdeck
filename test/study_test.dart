// Run directly with "dart test/study_test.dart". No Flutter binding needed.
import 'dart:convert';

import '../lib/session.dart';
import '../lib/study.dart';

void check(bool result, String reason) {
  if (!result) throw StateError(reason);
}

void main() {
  final today = DateTime(2028, 2, 28);
  final exam = Exam('模拟考试', shiftDate(today, 21), 61, [
    const Subject('m', '数学', 5),
    const Subject('g', '地理', 3),
    const Subject('x', '自选科目', 2),
  ]);
  final first = makePlan(exam, today);
  check(first.map((t) => t.minutes).join(',') == '31,18,12', '余数分配错误');
  check(first.first.subject == '数学', '优先安排权重较大的科目');
  check(first.last.topic.isNotEmpty, '自定义科目也要有主题');

  for (final days in [-1, 0, 1, 7, 8, 21]) {
    for (final budget in [1, 8, 20, 44, 60, 91, 181, 1440]) {
      exam.minutes = budget;
      exam.date = shiftDate(today, days);
      final tasks = makePlan(exam, today);
      final sum = tasks.fold<int>(0, (s, t) => s + t.minutes);
      check(sum == budget, '总分钟不匹配，预算 $budget，剩余 $days 天');
      check(tasks.map((t) => t.id).toSet().length == tasks.length, '任务 ID 重复');
      check(tasks.every((t) => t.minutes > 0 && t.minutes <= 45), '单个任务超限');
      if (days <= 3) {
        check(tasks.every((t) => t.minutes <= 20), '考前应缩短单次练习');
      }
    }
  }

  exam.minutes = 10;
  exam.date = shiftDate(today, 40);
  final rotation = <String, int>{};
  for (var i = 0; i < 10; i++) {
    final task = makePlan(exam, shiftDate(today, i)).single;
    rotation.update(task.subject, (n) => n + 1, ifAbsent: () => 1);
  }
  check(rotation['数学'] == 5 && rotation['地理'] == 3 && rotation['自选科目'] == 2,
      '短计划应按权重轮换');
  check(makePlan(Exam('空计划', today, 90, []), today).isEmpty, '空科目列表');
  check(daysBetween(today, DateTime(2028, 3)) == 2, '闰日应计入倒计时');

  final note = Mistake('n1', '物理', '核对单位', today);
  var date = today;
  for (final interval in [3, 7, 14, 14]) {
    check(note.isDue(date), '到期日当天应可复习');
    check(note.nextInterval == interval, '预告的间隔与实际不一致');
    note.review(date, remembered: true);
    check(daysBetween(date, note.due) == interval, '回看间隔错误');
    check(!note.isDue(shiftDate(note.due, -1)), '不应提前到期');
    date = note.due;
  }
  final lateDay = shiftDate(date, 4);
  note.review(lateDay, remembered: false);
  check(note.interval == 1 && note.due == shiftDate(lateDay, 1), '逾期重置应从今天算起');

  final begin = DateTime(2028, 2, 28, 23, 58);
  final timer = Session(minutes: 15, subject: '', startDay: dayKey(begin))
    ..sinceMs = begin.millisecondsSinceEpoch;
  final totals = <String, int>{};
  timer.settle(begin.add(const Duration(minutes: 3)), totals);
  check(totals['2028-02-28'] == 120000 && totals['2028-02-29'] == 60000,
      '跨午夜应分摊到两个自然日');
  final resume = begin.add(const Duration(minutes: 10));
  check(timer.remaining(resume) == 12 * 60000, '暂停不应扣时');
  timer.sinceMs = resume.millisecondsSinceEpoch;
  final copy = Session.fromJson(jsonDecode(jsonEncode(timer.toJson())) as Json);
  final later = resume.add(const Duration(hours: 3));
  copy.settle(later, totals);
  copy.settle(later, totals);
  check(copy.workedMs == 15 * 60000, '重启后应封顶且只结算一次');
  check(totals['2028-02-29'] == 13 * 60000, '跨日恢复计时错误');
  check(streakDays(DateTime(2028, 3), totals.containsKey) == 2, '今日未打卡时保留昨天的连续记录');
  check(streakDays(DateTime(2028, 3, 2), totals.containsKey) == 0, '中断后归零');
}
