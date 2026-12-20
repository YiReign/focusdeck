import 'dart:ui';

import 'package:flutter/material.dart';

import 'app_state.dart';
import 'pages/focus_page.dart';
import 'pages/home_page.dart';
import 'pages/mistakes_page.dart';
import 'pages/progress_page.dart';
import 'widgets/glass_card.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FocusDeckApp());
}

class FocusDeckApp extends StatefulWidget {
  const FocusDeckApp({super.key});

  @override
  State<FocusDeckApp> createState() => _FocusDeckAppState();
}

class _FocusDeckAppState extends State<FocusDeckApp> {
  late final AppState _appState;

  @override
  void initState() {
    super.initState();
    _appState = AppState()..initialize();
  }

  @override
  void dispose() {
    _appState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FocusDeck',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppPalette.accent,
          brightness: Brightness.light,
          surface: AppPalette.background,
        ),
        scaffoldBackgroundColor: AppPalette.background,
        useMaterial3: true,
        fontFamilyFallback: const <String>['PingFang SC', 'Noto Sans CJK SC'],
        textTheme: const TextTheme(
          headlineMedium: TextStyle(
            color: AppPalette.ink,
            fontSize: 28,
            height: 1.08,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.5,
          ),
          titleLarge: TextStyle(
            color: AppPalette.ink,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
          titleMedium: TextStyle(
            color: AppPalette.ink,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          bodyLarge: TextStyle(
            color: AppPalette.ink,
            fontSize: 16,
            height: 1.45,
          ),
          bodyMedium: TextStyle(
            color: AppPalette.ink,
            fontSize: 15,
            height: 1.45,
          ),
          bodySmall: TextStyle(
            color: AppPalette.secondary,
            fontSize: 13,
            height: 1.35,
          ),
        ),
        dividerColor: Colors.black.withValues(alpha: 0.08),
        checkboxTheme: CheckboxThemeData(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
          side: const BorderSide(color: AppPalette.secondary, width: 1.2),
          fillColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? AppPalette.accent
                : Colors.transparent;
          }),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: AppPalette.accent,
            foregroundColor: Colors.white,
            textStyle: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.48),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(
              color: Colors.black.withValues(alpha: 0.10),
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(
              color: Colors.black.withValues(alpha: 0.10),
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppPalette.accent, width: 1.4),
          ),
        ),
      ),
      home: FocusDeckShell(appState: _appState),
    );
  }
}

class FocusDeckShell extends StatefulWidget {
  const FocusDeckShell({required this.appState, super.key});

  final AppState appState;

  @override
  State<FocusDeckShell> createState() => _FocusDeckShellState();
}

class _FocusDeckShellState extends State<FocusDeckShell> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomePage(
        appState: widget.appState,
        onStartFocus: () => setState(() => _selectedIndex = 1),
      ),
      FocusPage(
        appState: widget.appState,
        onReturnHome: () => setState(() => _selectedIndex = 0),
      ),
      MistakesPage(appState: widget.appState),
      ProgressPage(appState: widget.appState),
    ];

    return Scaffold(
      extendBody: true,
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: _GlassBottomNavigation(
        selectedIndex: _selectedIndex,
        onSelected: (index) => setState(() => _selectedIndex = index),
      ),
    );
  }
}

class _GlassBottomNavigation extends StatelessWidget {
  const _GlassBottomNavigation({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const _items = <({IconData icon, String label})>[
    (icon: Icons.today_outlined, label: '今日计划'),
    (icon: Icons.timer_outlined, label: '专注'),
    (icon: Icons.menu_book_outlined, label: '错题本'),
    (icon: Icons.bar_chart_outlined, label: '进度'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            key: const Key('glass-bottom-navigation'),
            height: 68,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.58),
                width: 1,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              children: List<Widget>.generate(_items.length, (index) {
                final item = _items[index];
                final selected = selectedIndex == index;
                return Expanded(
                  child: Semantics(
                    selected: selected,
                    button: true,
                    label: item.label,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: () => onSelected(index),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        decoration: BoxDecoration(
                          color: selected
                              ? AppPalette.accent.withValues(alpha: 0.10)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(
                              item.icon,
                              size: 22,
                              color: selected
                                  ? AppPalette.accent
                                  : AppPalette.secondary,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.label,
                              maxLines: 1,
                              style: TextStyle(
                                color: selected
                                    ? AppPalette.accent
                                    : AppPalette.secondary,
                                fontSize: 11,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}
