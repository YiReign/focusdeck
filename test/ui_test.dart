import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusdeck/main.dart';
import 'package:focusdeck/ui/guide.dart';
import 'package:focusdeck/glass/surface.dart';
import 'package:focusdeck/ui/shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Use bounded frames while the countdown is running.
Future<void> press(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 480));
  await tester.pump();
}

// Decode the large asset outside the widget test's fake clock.
class _TestBundle extends CachingAssetBundle {
  _TestBundle(this.catalog);
  final String catalog;

  @override
  Future<ByteData> load(String key) => rootBundle.load(key);

  @override
  Future<String> loadString(String key, {bool cache = true}) async =>
      key == 'assets/curriculum.json'
      ? catalog
      : super.loadString(key, cache: cache);
}

Future<void> openSetup(WidgetTester tester) async {
  final catalog = await tester.runAsync(
    () => rootBundle.loadString('assets/curriculum.json'),
  );
  await tester.pumpWidget(
    DefaultAssetBundle(
      bundle: _TestBundle(catalog!),
      child: const FocusDeckApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> onboard(WidgetTester tester, {bool us = false}) async {
  await openSetup(tester);
  await press(tester, us ? 'United States' : '中国 · China');
  await press(tester, us ? 'Mathematics' : '数学');
  await press(tester, '8');
  final create = find.text(us ? 'Create my plan' : '生成计划');
  await tester.scrollUntilVisible(create, 200);
  await tester.pumpAndSettle();
  await tester.tap(create);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'First task goes directly to focus, then returns for explicit completion',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await onboard(tester, us: true);
      final deck = tester.widget<Shell>(find.byType(Shell)).deck;
      final first = deck.tasks.first;
      expect(tester.widget<GuideSteps>(find.byType(GuideSteps)).completed, 3);
      await press(tester, 'Start focus');
      expect(deck.session!.taskId, first.id);
      await press(tester, 'End');
      await press(tester, 'Skip break and return to Today');
      expect(tester.widget<GuideSteps>(find.byType(GuideSteps)).completed, 4);
      expect(deck.completed, 0);
      await press(tester, 'Mark done');
      expect(deck.isDone(first), isTrue);
      expect(find.byType(GuideSteps), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Skip persists and the empty plan leads back into course selection',
    (tester) async {
      await openSetup(tester);
      await press(tester, '中文');
      await press(tester, '跳过');
      await tester.pumpWidget(const SizedBox.shrink());
      await openSetup(tester);
      expect(find.text('今日计划'), findsOneWidget);
      await press(tester, '选择课程');
      await press(tester, '美国');
      await press(tester, 'Mathematics');
      await press(tester, 'Mathematics');
      expect(find.text('至少选择一个科目，才能生成计划。'), findsOneWidget);
      await press(tester, 'Mathematics');
      await press(tester, '生成计划');
      await tester.pumpAndSettle();
      expect(find.text('今日计划'), findsOneWidget);
      expect(find.byType(GuideSteps), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Only two bars or the current popover/sheet may sample the backdrop',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await onboard(tester, us: true);
      void budget(int count) {
        final filters = find.byType(BackdropFilter);
        expect(filters, findsNWidgets(count));
        var area = 0.0;
        for (var i = 0; i < count; i++) {
          final size = tester.getSize(filters.at(i));
          area += size.width * size.height;
          expect(
            find.ancestor(
              of: filters.at(i),
              matching: find.byType(LiquidGlassSurface),
            ),
            findsOneWidget,
          );
        }
        expect(area, lessThan(390 * 844 * .18));
      }

      budget(2);
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      budget(1);
      await tester.tapAt(const Offset(16, 420));
      await tester.pumpAndSettle();
      budget(2);
      await press(tester, 'Add task');
      await tester.pumpAndSettle();
      budget(1);
      await press(tester, 'Save');
      expect(find.text('Enter a task and 1–1440 minutes.'), findsOneWidget);
      final grip = find.byWidgetPredicate(
        (w) => w is LiquidGlassSurface && w.role == GlassRole.sheet,
      );
      await tester.fling(grip, const Offset(0, 220), 1300);
      await tester.pumpAndSettle();
      budget(2);
      final deck = tester.widget<Shell>(find.byType(Shell)).deck;
      deck.setTransparent(false);
      await tester.pumpAndSettle();
      budget(0);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Senior subjects create editable chapters on a narrow screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await openSetup(tester);
    await tester.scrollUntilVisible(find.text('Nigeria'), 250);
    await tester.pumpAndSettle();
    await press(tester, 'Nigeria');
    expect(find.textContaining('NERDC curricula'), findsOneWidget);
    expect(find.text('Study framework'), findsWidgets);
    expect(find.byType(Image), findsNothing);
    await press(tester, 'Mathematics');
    await press(tester, '12');
    await tester.ensureVisible(find.text('Science'));
    await press(tester, 'Science');
    await tester.scrollUntilVisible(find.text('Create my plan'), 200);
    await tester.pumpAndSettle();
    await press(tester, 'Create my plan');
    await tester.pumpAndSettle();
    final deck = tester.widget<Shell>(find.byType(Shell)).deck;
    expect(deck.region, 'NG');
    expect(deck.grade, 12);
    expect(deck.language, 'en');
    expect(deck.exam.subjects.map((s) => s.id), ['math', 'science']);
    expect(
      deck.exam.subjects.last.chapters.last.title,
      'Biodiversity in Nigerian wetlands',
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('小屏可直接选时长，完成一轮后回到今日，三点菜单进入设置', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await onboard(tester);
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
    await onboard(tester);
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
    await onboard(tester);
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

  testWidgets('English setup, edit and reorder a task, then switch language', (
    tester,
  ) async {
    await onboard(tester, us: true);
    final deck = tester.widget<Shell>(find.byType(Shell)).deck;
    expect(find.text('Today’s plan'), findsOneWidget);
    expect(find.text('Irrational numbers'), findsOneWidget);
    await press(tester, 'Add task');
    await tester.enterText(find.byType(TextField).first, 'Quiz');
    await tester.enterText(find.byType(TextField).last, '16');
    await tester.tap(find.byTooltip('Move up'));
    await tester.pump();
    await press(tester, 'Save');
    expect(deck.tasks[1].topic, 'Quiz');
    expect(deck.tasks[1].minutes, 16);
    await tester.tap(find.byTooltip('Edit task').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Review');
    await press(tester, 'Save');
    expect(deck.tasks.first.topic, 'Review');
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await press(tester, 'Settings');
    await press(tester, 'Language');
    await tester.pumpAndSettle();
    expect(find.text('课程网址'), findsOneWidget);
    await press(tester, '返回');
    expect(find.text('今日计划'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Manage chapters and replace courses on a narrow English screen',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await onboard(tester, us: true);
      final deck = tester.widget<Shell>(find.byType(Shell)).deck;
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      await press(tester, 'Settings');
      await press(tester, 'Chapters');
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      expect(deck.exam.subjects.first.chapters.first.done, isTrue);
      await press(tester, 'Irrational numbers');
      await tester.enterText(find.byType(TextField), 'Roots');
      await press(tester, 'Save');
      expect(deck.exam.subjects.first.chapters.first.title, 'Roots');
      await tester.tap(find.byIcon(Icons.close_rounded).last);
      await tester.pumpAndSettle();
      await press(tester, 'Courses');
      await tester.ensureVisible(find.text('United Kingdom'));
      await press(tester, 'United Kingdom');
      await press(tester, 'Maths');
      await tester.scrollUntilVisible(find.text('Create my plan'), 200);
      await tester.pumpAndSettle();
      await press(tester, 'Create my plan');
      await press(tester, 'Replace');
      await tester.pumpAndSettle();
      expect(deck.region, 'UK');
      expect(find.text('Today’s plan'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
