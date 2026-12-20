import 'dart:ui' as ui;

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

  test('Only the median of a full 60-frame window can lower the tier', () {
    final glass = GlassRuntime()..value = GlassTier.lens;
    addTearDown(glass.dispose);
    void frames(int n, int us) {
      for (var i = 0; i < n; i++) {
        glass.recordFrame(us);
      }
    }

    frames(29, 90000);
    frames(31, 16000);
    frames(59, 21000);
    expect(glass.value, GlassTier.lens);
    frames(1, 21000);
    expect(glass.value, GlassTier.blur);
    frames(60, 21000);
    frames(60, 9000);
    expect(glass.value, GlassTier.solid);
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
    await build(width: 320);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  // Exercise the actual compiled fragment on a known source without needing
  // an Impeller backdrop. This deliberately cannot validate device coordinates.
  test(
    'Compiled lens bends an edge stripe inward and leaves the center still',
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
      final output = ui.PictureRecorder();
      Canvas(
        output,
      ).drawRect(const Rect.fromLTWH(0, 0, 120, 48), Paint()..shader = shader);
      final result = output.endRecording();
      final image = await result.toImage(120, 48);
      result.dispose();
      final pixels = (await image.toByteData())!;
      image.dispose();
      int channel(int x) => pixels.getUint8(4 * (24 * 120 + x));
      expect(channel(1), greaterThan(200));
      expect(channel(59), lessThan(10));
      expect(channel(60), greaterThan(240));
      expect(channel(61), lessThan(10));
    },
  );
}
