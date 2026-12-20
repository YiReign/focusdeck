import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'deck.dart';
import 'ui/design.dart';
import 'ui/shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark.copyWith(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: paper,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));
  runApp(const FocusDeckApp());
}

class FocusDeckApp extends StatefulWidget {
  const FocusDeckApp({super.key});

  @override
  State<FocusDeckApp> createState() => _FocusDeckAppState();
}

class _FocusDeckAppState extends State<FocusDeckApp> {
  Deck? _deck;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final deck = Deck(prefs);
      setState(() => _deck = deck);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _deck?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final deck = _deck;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'FocusDeck',
      theme: ThemeData(
        useMaterial3: true,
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
          ? Shell(deck)
          : Scaffold(
              body: Center(
                child: _failed
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('无法读取本地复习记录', style: bodyStyle),
                          PlainAction('重试', onTap: () {
                            setState(() => _failed = false);
                            _load();
                          }),
                        ],
                      )
                    : const CircularProgressIndicator(color: pine, strokeWidth: 2),
              ),
            ),
    );
  }
}
