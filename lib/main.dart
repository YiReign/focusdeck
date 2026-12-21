import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'curriculum.dart';
import 'deck.dart';
import 'glass/runtime.dart';
import 'ui/setup.dart';
import 'ui/design.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle.dark.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: paper,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  unawaited(GlassRuntime.instance.prepare());
  runApp(const FocusDeckApp());
}

class FocusDeckApp extends StatefulWidget {
  const FocusDeckApp({super.key});

  @override
  State<FocusDeckApp> createState() => _FocusDeckAppState();
}

class _FocusDeckAppState extends State<FocusDeckApp> {
  late final AppLifecycleListener _lifecycle;
  Deck? _deck;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => unawaited(GlassRuntime.instance.prepare()),
    );
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final asset = await DefaultAssetBundle.of(context)
          .loadString('assets/curriculum.json', cache: false);
      if (!mounted) return;
      final deck = Deck(prefs, Curriculum(prefs, asset));
      unawaited(deck.curriculum.refresh());
      setState(() => _deck = deck);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _deck?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final deck = _deck;
    return ListenableBuilder(
      listenable: deck ?? const AlwaysStoppedAnimation(null),
      builder: (_, _) => MaterialApp(
        builder: (_, child) => GlassPreferences(
          transparent: deck?.transparent ?? true,
          child: child!,
        ),
        locale: Locale(deck?.language ?? 'en'),
        supportedLocales: const [Locale('en'), Locale('zh')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        debugShowCheckedModeBanner: false,
        title: 'FocusDeck',
        theme: ThemeData(
          useMaterial3: true,
          splashFactory: NoSplash.splashFactory,
          scaffoldBackgroundColor: paper,
          colorScheme: ColorScheme.fromSeed(seedColor: pine).copyWith(
            primary: pine,
            onPrimary: Colors.white,
            surface: paper,
            onSurface: ink,
            error: pine,
          ),
          iconTheme: const IconThemeData(color: ink),
          textSelectionTheme: const TextSelectionThemeData(
            cursorColor: pine,
            selectionColor: tint,
            selectionHandleColor: pine,
          ),
        ),
        home: deck != null
            ? (deck.needsSetup ? SetupPage(deck) : Shell(deck))
            : Scaffold(
                body: Center(
                  child: _failed
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Could not load your plan · 无法读取计划',
                              style: bodyStyle,
                            ),
                            PlainAction(
                              'Retry · 重试',
                              onTap: () {
                                setState(() => _failed = false);
                                _load();
                              },
                            ),
                          ],
                        )
                      : const CircularProgressIndicator(
                          color: pine,
                          strokeWidth: 2,
                        ),
                ),
              ),
      ),
    );
  }
}
