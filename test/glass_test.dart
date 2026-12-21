import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusdeck/glass/runtime.dart';
import 'package:focusdeck/glass/surface.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Unsupported, power saver and a broken asset all keep L2', () async {
    final glass = GlassRuntime();
    addTearDown(glass.dispose);
    var attempts = 0;
    Future<ui.FragmentProgram> missing(String key) async {
      attempts++;
      throw StateError('Missing $key');
    }

    await glass.prepare(supported: false, load: missing);
    await glass.prepare(
      supported: true,
      powerSaver: () async => true,
      load: missing,
    );
    expect(attempts, 0);
    await glass.prepare(
      supported: true,
      powerSaver: () async => false,
      load: missing,
    );
    expect(attempts, 1);
    expect(glass.program, isNull);
    expect(glass.value, GlassTier.blur);
  });

  test(
    'A late startup check cannot override battery saver on resume',
    () async {
      final glass = GlassRuntime();
      addTearDown(glass.dispose);
      final startup = Completer<bool>();
      var attempts = 0;
      final first = glass.prepare(
        supported: true,
        powerSaver: () => startup.future,
        load: (key) async {
          attempts++;
          return ui.FragmentProgram.fromAsset(key);
        },
      );
      await glass.prepare(supported: true, powerSaver: () async => true);
      startup.complete(false);
      await first;
      expect(attempts, 0);
      expect(glass.value, GlassTier.blur);
    },
  );

  test('Unknown power status still attempts the full effect', () async {
    final glass = GlassRuntime();
    addTearDown(glass.dispose);
    var attempts = 0;
    for (final status in [
      () async => null,
      () async => throw TimeoutException('power service'),
    ]) {
      await glass.prepare(
        supported: true,
        powerSaver: status,
        load: (key) async {
          attempts++;
          return ui.FragmentProgram.fromAsset(key);
        },
      );
      expect(
        glass.value,
        ui.ImageFilter.isShaderFilterSupported
            ? GlassTier.lens
            : GlassTier.blur,
      );
      await glass.prepare(supported: true, powerSaver: () async => true);
      expect(glass.value, GlassTier.blur);
    }
    expect(attempts, ui.ImageFilter.isShaderFilterSupported ? 1 : 2);
  });

  testWidgets('Solid fallback preserves layout and removes the filter', (
    tester,
  ) async {
    Future<void> build({
      bool contrast = false,
      bool transparent = true,
      double width = 200,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(320, 640),
              highContrast: contrast,
              disableAnimations: true,
            ),
            child: GlassPreferences(
              transparent: transparent,
              child: Center(
                child: LiquidGlassSurface(
                  role: GlassRole.top,
                  radius: 24,
                  child: SizedBox(
                    width: width,
                    height: 52,
                    child: const Center(child: Text('Control')),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    await build();
    final rect = tester.getRect(find.text('Control'));
    expect(find.byType(BackdropFilter), findsOneWidget);
    await build(contrast: true);
    expect(find.byType(BackdropFilter), findsNothing);
    expect(tester.getRect(find.text('Control')), rect);
    await build(transparent: false);
    expect(find.byType(BackdropFilter), findsNothing);
    expect(tester.getRect(find.text('Control')), rect);
    // Full-width controls used to exceed the area cutoff on small screens.
    await build(width: 320);
    expect(find.byType(BackdropFilter), findsOneWidget);
  });

  // Run with --enable-impeller to exercise the composed BackdropFilter.
  // The software renderer exercises the same layout with the L2 painter.
  testWidgets('2x capsule keeps its backdrop and highlights fixed on drag', (
    tester,
  ) async {
    final runtime = GlassRuntime.instance;
    await tester.runAsync(() => runtime.prepare(powerSaver: () async => false));
    final lens = ui.ImageFilter.isShaderFilterSupported;
    expect(runtime.value, lens ? GlassTier.lens : GlassTier.blur);
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(400, 320);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: const Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: Colors.black),
              Positioned(
                left: 0,
                right: 0,
                top: 82,
                height: 10,
                child: ColoredBox(color: Color(0xffff0000)),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 120,
                height: 10,
                child: ColoredBox(color: Color(0xff0000ff)),
              ),
              Positioned(
                top: 74,
                left: 24,
                right: 24,
                child: LiquidGlassSurface(
                  role: GlassRole.tabs,
                  radius: 32,
                  child: SizedBox(height: 64),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsOneWidget);
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(key),
    );
    Future<Uint8List> snapshot() async => (await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      try {
        return (await image.toByteData())!.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    }))!;
    final pixels = await snapshot();
    int channel(int y, int c) => pixels[4 * (y * 2 * 400 + 200) + c];
    int redness(int y) => channel(y, 0) - channel(y, 2);
    expect(redness(87), greaterThan(35));
    expect(redness(125), lessThan(-35));
    expect(redness(106).abs(), lessThan(8));
    expect(channel(106, 0), inInclusiveRange(110, 200));
    if (lens) {
      // The source is black at both edges. Inward displacement pulls the
      // red and blue stripes outwards, without reversing their order.
      expect(redness(77), greaterThan(85));
      expect(redness(135), lessThan(-85));
      expect(channel(74, 1), greaterThan(channel(77, 1)));
    }

    // The foreground is empty so dragging cannot change any rendered pixel.
    final foreground = find.descendant(
      of: find.byType(LiquidGlassSurface),
      matching: find.byType(Transform),
    );
    double scale() =>
        tester.widget<Transform>(foreground).transform.entry(0, 0);
    final filter = find.byType(BackdropFilter);
    final bounds = tester.getRect(filter);
    final gesture = await tester.startGesture(const Offset(48, 106));
    await tester.pumpAndSettle();
    expect(scale(), closeTo(.98, .0001));
    expect(tester.getRect(filter), bounds);
    final pressed = await snapshot();
    // Allow a subtle highlight lift, including rounding in the L2 painter.
    var maxDelta = 0;
    for (var i = 0; i < pixels.length; i++) {
      final delta = (pressed[i] - pixels[i]).abs();
      if (delta > maxDelta) maxDelta = delta;
    }
    expect(maxDelta, inInclusiveRange(1, 21));
    await gesture.moveTo(const Offset(152, 106));
    await tester.pumpAndSettle();
    expect(await snapshot(), orderedEquals(pressed));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(scale(), 1);
    expect(await snapshot(), orderedEquals(pixels));
  });

  // Exercise the actual compiled fragment on a known source without needing
  // an Impeller backdrop. This deliberately cannot validate device coordinates.
  test(
    'Compiled lens bends the rim and keeps sampling identical across presses',
    () async {
      final program = await ui.FragmentProgram.fromAsset(
        'shaders/liquid_glass.frag',
      );
      final shader = program.fragmentShader();
      addTearDown(shader.dispose);
      final source = ui.PictureRecorder();
      final canvas = Canvas(source);
      canvas.drawColor(Colors.black, BlendMode.src);
      canvas.drawRect(
        const Rect.fromLTWH(6, 0, 4, 48),
        Paint()..color = Colors.white,
      );
      canvas.drawRect(
        const Rect.fromLTWH(60, 0, 1, 48),
        Paint()..color = Colors.white,
      );
      final picture = source.endRecording();
      final texture = await picture.toImage(120, 48);
      picture.dispose();
      addTearDown(texture.dispose);
      shader.setImageSampler(0, texture);
      // The test supplies size and sampler explicitly because it paints to Canvas.
      const uniforms = <double>[
        120,
        48,
        0,
        0,
        120,
        48,
        24,
        12,
        7.2,
        .04,
        1.7,
        1,
        1,
        1,
        0,
        .28,
        .18,
        0,
        0,
        1,
      ];
      for (final (i, v) in uniforms.indexed) {
        shader.setFloat(i, v);
      }
      Future<Uint8List> render(double press) async {
        shader.setFloat(17, press);
        final output = ui.PictureRecorder();
        Canvas(output).drawRect(
          const Rect.fromLTWH(0, 0, 120, 48),
          Paint()..shader = shader,
        );
        final result = output.endRecording();
        final image = await result.toImage(120, 48);
        result.dispose();
        final pixels = (await image.toByteData())!;
        image.dispose();
        return pixels.buffer.asUint8List();
      }

      final pixels = await render(0);
      int channel(int x) => pixels[4 * (24 * 120 + x)];
      expect(channel(1), greaterThan(200));
      expect(channel(59), lessThan(10));
      expect(channel(60), greaterThan(240));
      expect(channel(61), lessThan(10));

      // With specular disabled, refraction and tint must be pixel-identical.
      shader.setFloat(14, .56);
      final tinted = await render(0);
      expect(await render(.5), orderedEquals(tinted));
      expect(await render(1), orderedEquals(tinted));
    },
  );
}
