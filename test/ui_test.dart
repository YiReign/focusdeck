import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusdeck/curriculum.dart';
import 'package:focusdeck/deck.dart';
import 'package:focusdeck/main.dart';
import 'package:focusdeck/ui/design.dart' show Copy, Panel, Press, dialogShape;
import 'package:focusdeck/ui/focus.dart';
import 'package:focusdeck/study.dart';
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

  testWidgets('设置切换主题色只更新强调元素，重启后导航仍使用所选颜色', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await openSetup(tester);
    await press(tester, 'Skip');
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await press(tester, 'Settings');
    final header = find.text('Theme color');
    ThemeData theme() => Theme.of(tester.element(header));
    final initial = theme();
    expect(initial.colorScheme.primary, Color(AccentColor.blue.argb));
    final red = find.byWidgetPredicate((w) => w is Press && w.label == 'Red');
    expect(tester.getSize(red).width, greaterThanOrEqualTo(44));
    await tester.tap(red);
    await tester.pumpAndSettle();

    final selected = Color(AccentColor.red.argb);
    expect(tester.widget<Press>(red).selected, isTrue);
    expect(tester.widget<Text>(find.text('Back')).style!.color, selected);
    expect(theme().colorScheme.primary, selected);
    expect(
      theme().colorScheme.primaryContainer,
      isNot(initial.colorScheme.primaryContainer),
    );
    expect(theme().scaffoldBackgroundColor, const Color(0xFFF5F7FA));
    expect(theme().colorScheme.surface, Colors.white);
    expect(theme().colorScheme.onSurface, initial.colorScheme.onSurface);
    expect(
      theme().colorScheme.outlineVariant,
      initial.colorScheme.outlineVariant,
    );
    await press(tester, 'Back');
    await tester.pumpAndSettle();
    Color? todayColor() =>
        tester.widget<Icon>(find.byIcon(Icons.today_outlined)).color;
    expect(todayColor(), selected);
    await tester.pumpWidget(const SizedBox.shrink());
    await openSetup(tester);
    expect(todayColor(), selected);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('纯白背景保留卡片描边，系统切换和重启保留浅色背景与强调色', (tester) async {
    final dispatcher = tester.platformDispatcher;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    dispatcher.platformBrightnessTestValue = Brightness.light;
    await openSetup(tester);
    await press(tester, 'Skip');
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await press(tester, 'Settings');
    await tester.pumpAndSettle();

    ThemeData theme() => Theme.of(tester.element(find.byType(Scaffold).last));
    SystemUiOverlayStyle bars() => tester
        .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
        )
        .value;
    Future<void> choose(String name) async {
      final dot = find.byWidgetPredicate((w) => w is Press && w.label == name);
      await tester.tap(dot);
      await tester.pumpAndSettle();
      expect(tester.widget<Press>(dot).selected, isTrue);
    }

    expect(find.text('Background'), findsOneWidget);
    expect(find.text('Light gray'), findsOneWidget);
    await choose('Purple');
    final lightScheme = theme().colorScheme;
    await choose('White');
    expect(theme().scaffoldBackgroundColor, Colors.white);
    expect(theme().colorScheme, lightScheme);
    final panel = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(Panel).first,
            matching: find.byType(Material),
          )
          .first,
    );
    expect(panel.color, Colors.white);
    final border = (panel.shape! as RoundedRectangleBorder).side;
    expect(border.width, greaterThan(0));
    expect(border.color, const Color(0xFFE5E7EB));

    dispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    final dark = theme().colorScheme;
    expect(dark.brightness, Brightness.dark);
    expect(theme().scaffoldBackgroundColor, const Color(0xFF0F1113));
    expect(dark.surface, const Color(0xFF1C1F24));
    expect(dark.onSurface, const Color(0xFFF2F4F7));
    expect(dark.onSurfaceVariant, const Color(0xFF9AA3AF));
    expect(dark.outlineVariant, const Color(0xFF2A2E35));
    expect(bars().statusBarIconBrightness, Brightness.light);
    expect(
      HSLColor.fromColor(dark.primary).hue,
      closeTo(HSLColor.fromColor(Color(AccentColor.purple.argb)).hue, 1),
    );
    await choose('Beige');
    expect(theme().scaffoldBackgroundColor, const Color(0xFF0F1113));
    expect(theme().colorScheme, dark);

    await tester.pumpWidget(const SizedBox.shrink());
    await openSetup(tester);
    expect(theme().colorScheme, dark);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.today_outlined)).color,
      dark.primary,
    );
    dispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(theme().scaffoldBackgroundColor, const Color(0xFFFAF6EF));
    expect(theme().colorScheme, lightScheme);
    expect(bars().statusBarIconBrightness, Brightness.dark);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('引导与已打开的任务编辑器跟随系统亮度', (tester) async {
    final dispatcher = tester.platformDispatcher;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    dispatcher.platformBrightnessTestValue = Brightness.dark;
    SharedPreferences.setMockInitialValues({'background_color': 0xFFEEF2F7});
    await openSetup(tester);
    expect(
      tester.widget<Text>(find.text('FocusDeck')).style!.color,
      const Color(0xFFF2F4F7),
    );
    await press(tester, 'Skip');
    await press(tester, 'Add task');
    await tester.pumpAndSettle();
    final editor = find.byWidgetPredicate(
      (w) => w is Material && w.shape == dialogShape,
    );
    expect(tester.widget<Material>(editor).color, const Color(0xFF1C1F24));
    await tester.enterText(find.byType(TextField).first, 'Review');
    dispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(tester.widget<Material>(editor).color, const Color(0xFFEEF2F7));
    expect(find.text('Review'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byType(TextField).first)
          .decoration!
          .fillColor,
      Colors.white,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final zh in [false, true]) {
    testWidgets(
      'Setup and Today at 130% with accessible controls (${zh ? "zh" : "en"})',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 640);
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        Future<void> checkPage(String title) async {
          expect(find.text(title), findsWidgets);
          expect(tester.takeException(), isNull, reason: title);
          await expectLater(
            tester,
            meetsGuideline(labeledTapTargetGuideline),
            reason: title,
          );
          await expectLater(
            tester,
            meetsGuideline(iOSTapTargetGuideline),
            reason: title,
          );
        }

        Future<void> reveal(String label) async {
          final target = find.text(label);
          // At large text sizes the list may not have built the book yet.
          if (target.evaluate().isEmpty) {
            await tester.scrollUntilVisible(target, 180);
          }
          await Scrollable.ensureVisible(tester.element(target), alignment: .4);
          await tester.pumpAndSettle();
        }

        await openSetup(tester);
        if (zh) await press(tester, '中文');
        await checkPage(zh ? '国家或地区' : 'Country or region');
        final region = zh ? '中国 · China' : 'United States';
        await reveal(region);
        await press(tester, region);
        await checkPage(zh ? '选择教材或大纲' : 'Choose a book or outline');
        final book = zh ? '数学' : 'Mathematics';
        await reveal(book);
        expect(
          find.text(zh ? '目录已核实' : 'Verified outline · Suggested topics'),
          findsWidgets,
        );
        if (zh) expect(find.textContaining('部分目录已核实'), findsWidgets);
        await press(tester, book);
        await checkPage(zh ? '年级与科目' : 'Grade and subjects');
        await press(tester, '8');
        if (zh) {
          expect(find.textContaining('章\n目录已核实'), findsWidgets);
          await press(tester, '9');
          expect(find.textContaining('章\n部分目录已核实'), findsWidgets);
          await press(tester, '8');
        }
        await press(tester, zh ? '生成计划' : 'Create my plan');
        await tester.pumpAndSettle();
        final today = zh ? '今日计划' : 'Today’s plan';
        await checkPage(today);
        expect(find.text('FocusDeck'), findsNothing);
        final shell = find.byType(Shell);
        final date = tester.widget<Shell>(shell).deck.today;
        final context = tester.element(shell);
        final subtitle = find.text(
          '${context.shortDate(date)}  ${context.weekDay(date)}',
        );
        final title = tester.getRect(find.text(today));
        expect(tester.getTopLeft(subtitle).dy, greaterThan(title.bottom));
        expect(tester.getTopLeft(subtitle).dx, title.left);
        Rect cornerButton(String tooltip) => tester.getRect(
          find.ancestor(
            of: find.byTooltip(tooltip),
            matching: find.byType(LiquidGlassSurface),
          ),
        );

        final more = zh ? '更多' : 'More';
        final button = cornerButton(more);
        expect(button.size, const Size.square(44));
        expect(title.right, lessThan(button.left));
        final start = zh ? '开始专注' : 'Start focus';
        await reveal(start);
        expect(cornerButton(more), button);
        await checkPage(start);
        await press(tester, start);
        await checkPage(zh ? '专注中' : 'Focusing');
        expect(find.byTooltip(more), findsNothing);
        expect(cornerButton(zh ? '退出' : 'Exit'), button);
        expect(find.text('1 / 2'), findsOneWidget);
        await press(tester, zh ? '结束' : 'End');
        await checkPage(zh ? '休息中' : 'On break');
        expect(find.text('2 / 2'), findsOneWidget);
        await press(
          tester,
          zh ? '跳过休息，返回今日' : 'Skip break and return to Today',
        );
        final done = zh ? '标为完成' : 'Mark done';
        await reveal(done);
        await press(tester, done);
        await tester.pumpAndSettle();
        expect(find.text(zh ? '学完了' : 'Finished'), findsOneWidget);
        await press(tester, zh ? '跳过' : 'Skip');
        await checkPage(today);
        await press(tester, zh ? '专注' : 'Focus');
        await checkPage(zh ? '25 分钟' : '25 min');
        expect(find.text('FocusDeck'), findsNothing);
        expect(cornerButton(more), button);
        await press(tester, zh ? '进度' : 'Progress');
        await tester.pumpAndSettle();
        await checkPage(zh ? '近 7 天专注' : 'Last 7 days');
        expect(find.text('FocusDeck'), findsNothing);
        expect(cornerButton(more), button);

        final days = find.bySemanticsLabel(RegExp(zh ? r'，专注 ' : r' focused$'));
        expect(days, findsNWidgets(7));
        for (var i = 0; i < 7; i++) {
          final size = tester.getSize(days.at(i));
          expect(size.width, greaterThanOrEqualTo(44));
          expect(size.height, greaterThanOrEqualTo(44));
        }
        await Scrollable.ensureVisible(
          tester.element(days.first),
          alignment: .4,
        );
        await tester.pumpAndSettle();
        expect(
          tester.getSemantics(days.last),
          isSemantics(isSelected: true, hasTapAction: true),
        );
        await tester.tap(days.first);
        await tester.pumpAndSettle();
        expect(
          tester.getSemantics(days.first),
          isSemantics(isSelected: true, hasTapAction: true),
        );
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('Budget warning and action follow the selected language', (
    tester,
  ) async {
    await onboard(tester, us: true);
    final deck = tester.widget<Shell>(find.byType(Shell)).deck;
    deck.skipGuide();
    deck.putTask('Lab', 20, null);
    await tester.pumpAndSettle();
    expect(find.text('20 min over budget'), findsOneWidget);
    expect(find.text('Rebalance auto tasks'), findsOneWidget);
    deck.setLanguage('zh');
    await tester.pumpAndSettle();
    expect(find.text('超出每日预算 20 分钟'), findsOneWidget);
    await tester.ensureVisible(find.text('调整自动任务时长'));
    await press(tester, '调整自动任务时长');
    await tester.pumpAndSettle();
    expect(find.textContaining('超出每日预算'), findsNothing);
    expect(deck.tasks.last.minutes, 20);
    expect(deck.tasks.plannedMinutes, 90);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Disabled animations cannot advance the countdown past wall time',
    (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final raw = await tester.runAsync(
        () => rootBundle.loadString('assets/curriculum.json'),
      );
      final prefs = await SharedPreferences.getInstance();
      var now = DateTime(2026, 12, 20, 10);
      final deck = Deck(prefs, Curriculum(prefs, raw!), clock: () => now);
      addTearDown(deck.dispose);
      deck.start(minutes: 1);
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: TimerPage(deck, deck.session!))),
      );
      expect(find.text('01:00'), findsOneWidget);
      now = now.add(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('00:56'), findsOneWidget);
      now = now.add(const Duration(milliseconds: 55999));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('00:01'), findsOneWidget);
      now = now.add(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.text('00:00'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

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
      await press(tester, 'Finished');
      expect(deck.chapterFor(first)!.done, isTrue);
      expect(deck.tasks.where(deck.isDone).single.id, first.id);
      await press(tester, 'Progress');
      expect(find.text('Chapter coverage'), findsOneWidget);
      expect(
        find.text('1/${deck.exam.subjects.single.chapters.length}'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Setup applies the edited exam date and daily time to the plan', (
    tester,
  ) async {
    await openSetup(tester);
    await press(tester, 'United States');
    await press(tester, 'Mathematics');
    final initial = shiftDate(DateTime.now(), 21);
    expect(find.text(dayKey(initial)), findsOneWidget);
    expect(find.text('90 min'), findsOneWidget);
    await press(tester, 'Exam date');
    final selected = shiftDate(initial, initial.day == 1 ? 1 : -1);
    await tester.tap(
      find.descendant(
        of: find.byType(CalendarDatePicker),
        matching: find.text('${selected.day}'),
      ),
    );
    await tester.pumpAndSettle();
    await press(tester, 'OK');
    expect(find.text(dayKey(selected)), findsOneWidget);
    await press(tester, 'Daily time');
    await press(tester, '15 min');
    await tester.pumpAndSettle();
    expect(find.text('90 min'), findsNothing);
    await press(tester, 'Create my plan');
    final deck = tester.widget<Shell>(find.byType(Shell)).deck;
    expect(deck.exam.date, selected);
    expect(deck.exam.minutes, 15);
    expect(deck.tasks.single.minutes, 15);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Carried tasks show a localized label and complete without a chapter prompt',
    (tester) async {
      await openSetup(tester);
      await press(tester, 'Skip');
      final deck = tester.widget<Shell>(find.byType(Shell)).deck;
      deck.putTask('Essay', 25, null);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());

      const key = 'focusdeck.study.v1';
      final prefs = await SharedPreferences.getInstance();
      final saved = jsonDecode(prefs.getString(key)!) as Json;
      saved['editDay'] = dayKey(shiftDate(deck.today, -1));
      await prefs.setString(key, jsonEncode(saved));
      await openSetup(tester);
      expect(find.textContaining('Carried over'), findsOneWidget);
      final restored = tester.widget<Shell>(find.byType(Shell)).deck;
      restored.setLanguage('zh');
      await tester.pumpAndSettle();
      expect(find.textContaining('昨天留下'), findsOneWidget);
      await press(tester, '标为完成');
      expect(restored.completed, 1);
      expect(find.byType(AlertDialog), findsNothing);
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

  testWidgets('覆盖升级首次从国家选择开始，生成计划后重启不再要求选课', (tester) async {
    const key = 'focusdeck.study.v1';
    await openSetup(tester);
    expect(find.text('Country or region'), findsOneWidget);
    await press(tester, 'Skip');
    await tester.pumpWidget(const SizedBox.shrink());
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
    saved
      ..remove('guideVersion')
      ..['version'] = 3
      ..['needsSetup'] = false
      ..['guide'] = false;
    await prefs.setString(key, jsonEncode(saved));

    await openSetup(tester);
    expect(find.text('Country or region'), findsOneWidget);
    await press(tester, 'United States');
    await press(tester, 'Mathematics');
    expect(find.byType(BackdropFilter), findsNothing);
    await press(tester, '8');
    await press(tester, 'Create my plan');
    expect(find.text('Today’s plan'), findsOneWidget);
    expect(find.text('Irrational numbers'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await openSetup(tester);
    expect(find.text('Today’s plan'), findsOneWidget);
    expect(tester.widget<GuideSteps>(find.byType(GuideSteps)).completed, 3);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('设置可重走完整引导，取消更换和跳过不会覆盖原计划', (tester) async {
    await onboard(tester);
    final deck = tester.widget<Shell>(find.byType(Shell)).deck;
    deck.toggle(deck.tasks.first);
    final oldTask = deck.tasks.first.id;

    Future<void> replay() async {
      await tester.tap(find.byTooltip('更多'));
      await tester.pumpAndSettle();
      await press(tester, '设置');
      await tester.ensureVisible(find.text('重新查看引导'));
      await press(tester, '重新查看引导');
      await tester.pumpAndSettle();
      expect(find.text('国家或地区'), findsOneWidget);
      expect(find.text('跳过'), findsOneWidget);
      await press(tester, '中国 · China');
      await press(tester, '数学');
      await press(tester, '生成计划');
      await tester.pumpAndSettle();
      expect(find.text('更换课程？'), findsOneWidget);
    }

    await replay();
    await press(tester, '取消');
    await press(tester, '跳过');
    expect(deck.tasks.first.id, oldTask);
    expect(deck.isDone(deck.tasks.first), isTrue);
    await replay();
    await press(tester, '更换');
    await tester.pumpAndSettle();
    expect(find.text('今日计划'), findsOneWidget);
    expect(find.byType(GuideSteps), findsOneWidget);
    expect(deck.grade, 7);
    expect(deck.exam.subjects.single.chapters, isNotEmpty);
    expect(deck.completed, 1);
    await press(tester, '跳过');
    await tester.pumpWidget(const SizedBox.shrink());
    await openSetup(tester);
    expect(find.text('今日计划'), findsOneWidget);
    expect(find.byType(GuideSteps), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Only the corner button and tabs or the open overlay sample the backdrop',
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
      final button = find.ancestor(
        of: find.byTooltip('More'),
        matching: find.byType(LiquidGlassSurface),
      );
      expect(tester.getSize(button), const Size.square(44));
      expect(tester.widget<LiquidGlassSurface>(button).radius, 22);
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);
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
    expect(find.text('Suggested topics'), findsWidgets);
    expect(find.byType(Image), findsNothing);
    await press(tester, 'Mathematics');
    await press(tester, '12');
    await tester.ensureVisible(find.text('Science'));
    await tester.pumpAndSettle();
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
    await tester.tap(find.byTooltip('退出'));
    await tester.pumpAndSettle();
    expect(find.text('退出本次专注？'), findsOneWidget);
    await press(tester, '取消');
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
    await press(tester, '跳过');
    expect(deck.chapterFor(task)!.done, isFalse);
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
