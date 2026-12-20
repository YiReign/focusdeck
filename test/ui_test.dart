import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusdeck/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('小屏可直接开始自由专注，完成一轮后回到今日', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const FocusDeckApp());
    await tester.pumpAndSettle();
    expect(find.text('下一个任务'), findsOneWidget);

    // Use bounded frames so an active 15-minute timer never blocks settling.
    Future<void> press(String label) async {
      await tester.tap(find.text(label));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 480));
      await tester.pump();
    }

    await press('专注');
    await press('15 分钟');
    expect(find.text('15:00'), findsOneWidget);
    await press('开始专注');
    await press('暂停');
    expect(find.text('已暂停'), findsOneWidget);
    await press('继续');
    await press('结束');
    expect(find.text('记录错题'), findsOneWidget);
    expect(find.text('拍照'), findsOneWidget);
    expect(find.text('相册选图'), findsOneWidget);
    expect(find.text('手动输入'), findsOneWidget);
    await press('跳过，直接休息');
    await press('跳过休息，开始回看');
    await press('记住了');
    await press('还不熟');
    expect(find.text('本轮完成'), findsOneWidget);
    await press('返回今日');
    expect(find.text('今日计划'), findsOneWidget);

    await press('错题');
    expect(find.text('之后回看'), findsOneWidget);
    await press('进度');
    expect(find.text('近 7 天专注'), findsOneWidget);
    expect(find.text('设置'), findsNothing);
    await tester.tap(find.byTooltip('更多'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.text('科目与权重'), findsOneWidget);
    await press('返回');
    expect(find.text('近 7 天专注'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('错题面板先显示图片入口，仍能手动添加纯文字', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const FocusDeckApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('错题'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新增错题'));
    await tester.pumpAndSettle();
    expect(find.text('拍照'), findsOneWidget);
    expect(find.text('相册选图'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('手动输入'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '检查题干中的单位');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('保存错题'));
    await tester.tap(find.text('保存错题'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('检查题干中的单位'), 180);
    expect(find.text('检查题干中的单位'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
