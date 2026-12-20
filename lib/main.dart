import 'package:flutter/material.dart';

void main() {
  runApp(const FocusDeckApp());
}

class FocusDeckApp extends StatelessWidget {
  const FocusDeckApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FocusDeck',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF5B67F1)),
        useMaterial3: true,
      ),
      home: const Scaffold(body: Center(child: Text('FocusDeck'))),
    );
  }
}
