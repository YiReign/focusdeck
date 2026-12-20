import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusdeck/main.dart';
import 'package:focusdeck/ui/shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Use bounded frames while the countdown is running.
Future<void> press(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 480));
  await tester.pump();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('小屏可直接选时长，完成一轮后回到今日，三点菜单进入设置', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const FocusDeckApp());
    await tester.pumpAndSettle();
    expect(find.text('下一个任务'), findsOneWidget);
    expect(find.byIcon(Icons.today_outlined), findsOneWidget);
    expect(find.byIcon(Icons.timer_outlined), findsOneWidget);
    expect(find.byIcon(Icons.bar_chart_rounded), findsOneWidget);

    await press(tester, '专注');
    expect(find.text('选择科目（可选）'), findsOneWidget);
    expect(find.text('25 分钟'), findsOneWidget);
    expect(find.text('45 分钟'), findsOneWidget);
    await press(tester, '15 分钟');
    expect(find.text('专注中'), findsOneWidget);
    expect(find.text('15:00'), findsOneWidget);
    await press(tester, '暂停');
    expect(find.text('已暂停'), findsOneWidget);
    await press(tester, '继续');
    await press(tester, '结束');
    expect(find.text('休息中'), findsOneWidget);
    expect(find.text('05:00'), findsOneWidget);
    await press(tester, '跳过休息，返回今日');
    expect(find.text('今日计划'), findsOneWidget);

    await press(tester, '进度');
    expect(find.text('近 7 天专注'), findsOneWidget);
    expect(find.text('设置'), findsNothing);
    await tester.tap(find.byTooltip('更多'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.text('科目与权重'), findsOneWidget);
    await press(tester, '返回');
    expect(find.text('近 7 天专注'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('自由专注可先选科目，点击默认时长也立即开始', (tester) async {
    await tester.pumpWidget(const FocusDeckApp());
    await tester.pumpAndSettle();
    await press(tester, '专注');
    await press(tester, '选择科目（可选）');
    await press(tester, '数学');
    await press(tester, '25 分钟');
    expect(find.text('数学'), findsOneWidget);
    expect(find.text('本轮 25 分钟'), findsOneWidget);
    expect(find.text('专注中'), findsOneWidget);
    await press(tester, '结束');
    await press(tester, '跳过休息，返回今日');
    await press(tester, '专注');
    await press(tester, '45 分钟');
    expect(find.text('本轮 45 分钟'), findsOneWidget);
    expect(find.text('专注中'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('从计划选任意任务，休息后回到对应任务打勾', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(const FocusDeckApp());
    await tester.pumpAndSettle();
    final deck = tester.widget<Shell>(find.byType(Shell)).deck;
    final task = deck.tasks[1];
    await press(tester, task.topic);
    expect(find.text('专注中'), findsOneWidget);
    expect(find.text(task.topic), findsOneWidget);
    await press(tester, '结束');
    await press(tester, '跳过休息，返回今日');
    expect(find.text('刚刚专注'), findsOneWidget);
    expect(deck.completed, 0);
    await press(tester, '标为完成');
    expect(deck.isDone(task), isTrue);
    expect(find.textContaining('已完成 1/'), findsOneWidget);
    await press(tester, '进度');
    expect(find.text('完成任务'), findsOneWidget);
    expect(deck.completed, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
