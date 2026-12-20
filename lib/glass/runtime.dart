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
  final _frames = <int>[];

  Future<void> prepare({
    bool? supported,
    Future<ui.FragmentProgram> Function(String)? load,
    Future<bool?> Function()? powerSaver,
  }) async {
    if (!(supported ?? ui.ImageFilter.isShaderFilterSupported)) return;
    try {
      if (await (powerSaver ?? _lowPower)() == true) return;
      program = await (load ?? ui.FragmentProgram.fromAsset)(
        'shaders/liquid_glass.frag',
      ).timeout(const Duration(seconds: 2));
      final shader = program!.fragmentShader();
      try {
        ui.ImageFilter.shader(shader);
      } finally {
        shader.dispose();
      }
      value = GlassTier.lens;
    } catch (error) {
      program = null;
      debugPrint('Liquid glass unavailable, using L2 ($error)');
    }
  }

  Future<bool?> _lowPower() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await const MethodChannel('focusdeck/power')
          .invokeMethod<bool>('saving')
          .timeout(const Duration(milliseconds: 300));
    } on MissingPluginException {
      return false;
    }
  }

  void timings(List<ui.FrameTiming> timings) {
    for (final frame in timings) {
      recordFrame(frame.totalSpan.inMicroseconds);
    }
  }

  void recordFrame(int micros) {
    if (value == GlassTier.solid) return;
    _frames.add(micros);
    if (_frames.length < 60) return;
    _frames.sort();
    if (_frames[29] + _frames[30] > 40000) {
      value = GlassTier.values[value.index - 1];
      debugPrint('Glass reduced to ${value.name} after 60 slow frames');
    }
    _frames.clear();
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
