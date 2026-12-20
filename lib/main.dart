import 'package:flutter/material.dart';

import 'app_state.dart';
import 'pages/focus_page.dart';
import 'pages/home_page.dart';
import 'pages/mistakes_page.dart';
import 'pages/progress_page.dart';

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
          seedColor: const Color(0xFF5B67F1),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F6FC),
        useMaterial3: true,
        fontFamilyFallback: const <String>['PingFang SC', 'Noto Sans CJK SC'],
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white.withOpacity(0.94),
          indicatorColor: const Color(0xFFDEE2FF),
          elevation: 0,
          labelTextStyle: WidgetStateProperty.all(
            const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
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
      HomePage(appState: widget.appState),
      FocusPage(appState: widget.appState),
      MistakesPage(appState: widget.appState),
      ProgressPage(appState: widget.appState),
    ];

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: SafeArea(
        top: false,
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) {
            setState(() => _selectedIndex = index);
          },
          destinations: const <NavigationDestination>[
            NavigationDestination(
              icon: Icon(Icons.today_outlined),
              selectedIcon: Icon(Icons.today_rounded),
              label: '今日计划',
            ),
            NavigationDestination(
              icon: Icon(Icons.timer_outlined),
              selectedIcon: Icon(Icons.timer_rounded),
              label: '专注',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book_rounded),
              label: '错题本',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart_rounded),
              label: '进度',
            ),
          ],
        ),
      ),
    );
  }
}
