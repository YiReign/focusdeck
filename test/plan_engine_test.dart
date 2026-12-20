import 'package:flutter_test/flutter_test.dart';
import 'package:focusdeck/models.dart';
import 'package:focusdeck/plan_engine.dart';

void main() {
  const engine = PlanEngine();
  const subjects = <SubjectWeight>[
    SubjectWeight(name: '数学', weight: 4),
    SubjectWeight(name: '语文', weight: 1),
    SubjectWeight(name: '英语', weight: 2),
  ];

  test('plan is deterministic and uses all available minutes', () {
    final date = DateTime(2026, 12, 20);
    final first = engine.generate(
      daysUntilExam: 120,
      subjects: subjects,
      dailyMinutes: 120,
      date: date,
    );
    final second = engine.generate(
      daysUntilExam: 120,
      subjects: subjects,
      dailyMinutes: 120,
      date: date,
    );

    expect(first.map((task) => task.id), second.map((task) => task.id));
    expect(first.fold<int>(0, (sum, task) => sum + task.minutes), 120);
    expect(first, isNotEmpty);
    expect(first.every((task) => task.minutes > 0), isTrue);
  });

  test('plan rotates when the date changes', () {
    final first = engine.generate(
      daysUntilExam: 120,
      subjects: subjects,
      dailyMinutes: 90,
      date: DateTime(2026, 12, 20),
    );
    final nextDay = engine.generate(
      daysUntilExam: 119,
      subjects: subjects,
      dailyMinutes: 90,
      date: DateTime(2026, 12, 21),
    );

    expect(
      first.map((task) => task.label),
      isNot(equals(nextDay.map((task) => task.label))),
    );
  });

  test('empty inputs produce an empty plan', () {
    expect(
      engine.generate(
        daysUntilExam: 10,
        subjects: const <SubjectWeight>[],
        dailyMinutes: 120,
        date: DateTime(2026, 12, 20),
      ),
      isEmpty,
    );
  });

  test('custom subjects use generic topics and higher weights appear more', () {
    const customSubjects = <SubjectWeight>[
      SubjectWeight(name: '机器人', weight: 5),
      SubjectWeight(name: '数学', weight: 1),
    ];
    final plan = engine.generate(
      daysUntilExam: 80,
      subjects: customSubjects,
      dailyMinutes: 175,
      date: DateTime(2026, 12, 20),
    );
    final customTasks = plan.where((task) => task.subject == '机器人').toList();
    final mathTasks = plan.where((task) => task.subject == '数学').toList();

    expect(customTasks.length, greaterThan(mathTasks.length));
    expect(
      customTasks.every(
        (task) => PlanEngine.genericTopics.contains(task.topic),
      ),
      isTrue,
    );
  });
}
