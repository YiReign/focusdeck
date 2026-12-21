import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

enum GlassTier { solid, blur, lens }

/// One program per process. A shader instance belongs to one surface only.
class GlassRuntime extends ValueNotifier<GlassTier> {
  GlassRuntime() : super(GlassTier.blur);
  static final instance = GlassRuntime();
  ui.FragmentProgram? program;
  int _request = 0;

  Future<void> prepare({
    bool? supported,
    Future<ui.FragmentProgram> Function(String)? load,
    Future<bool?> Function()? powerSaver,
  }) async {
    // A resume can overlap startup. Only the latest power check may set the tier.
    final request = ++_request;
    if (!(supported ?? ui.ImageFilter.isShaderFilterSupported)) {
      value = GlassTier.blur;
      return;
    }
    bool? saving;
    try {
      saving = await (powerSaver ?? _lowPower)().timeout(
        const Duration(milliseconds: 300),
      );
    } on Exception catch (error) {
      // A missing or slow power service is not a battery saver signal.
      debugPrint('Could not read battery saver status ($error)');
    }
    if (request != _request) return;
    if (saving == true) {
      value = GlassTier.blur;
      return;
    }
    try {
      final loaded =
          program ??
          await (load ?? ui.FragmentProgram.fromAsset)(
            'shaders/liquid_glass.frag',
          );
      if (request != _request) return;
      final shader = loaded.fragmentShader();
      try {
        ui.ImageFilter.shader(shader);
      } finally {
        shader.dispose();
      }
      program = loaded;
      value = GlassTier.lens;
    } catch (error) {
      if (request != _request) return;
      program = null;
      value = GlassTier.blur;
      debugPrint('Liquid glass unavailable, using L2 ($error)');
    }
  }

  Future<bool?> _lowPower() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    return const MethodChannel('focusdeck/power').invokeMethod<bool>('saving');
  }

  void shaderFailed(Object error) {
    debugPrint('Glass filter failed ($error)');
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (value == GlassTier.lens) value = GlassTier.blur;
    });
  }
}

class GlassPreferences extends InheritedWidget {
  const GlassPreferences({
    super.key,
    required this.transparent,
    required super.child,
  });
  final bool transparent;

  static bool enabled(BuildContext context) =>
      (context
              .dependOnInheritedWidgetOfExactType<GlassPreferences>()
              ?.transparent ??
          true) &&
      !MediaQuery.highContrastOf(context);

  @override
  bool updateShouldNotify(GlassPreferences oldWidget) =>
      transparent != oldWidget.transparent;
}
