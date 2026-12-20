import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusdeck/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('FocusDeck opens on the today plan tab', (tester) async {
    await tester.pumpWidget(const FocusDeckApp());
    await tester.pumpAndSettle();

    expect(find.text('今日计划'), findsWidgets);
    expect(find.text('今日复习'), findsOneWidget);
    expect(find.text('期末考试（示例）'), findsOneWidget);
    expect(find.text('编辑考试'), findsOneWidget);
    expect(
      find.text('选任务 → 专注 → 记错题 → 休息 → 回看到期错题。'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('glass-bottom-navigation')), findsOneWidget);
    expect(find.text('专注'), findsOneWidget);
    expect(find.text('错题本'), findsOneWidget);
    expect(find.text('进度'), findsOneWidget);
  });
}
