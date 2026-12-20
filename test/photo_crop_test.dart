import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusdeck/note_images.dart';
import 'package:focusdeck/scan.dart';
import 'package:focusdeck/ui/note_photo.dart';
import 'package:focusdeck/ui/photo_crop.dart';
import 'package:image/image.dart' as img;

void main() {
  late Directory dir;
  late File file;
  late NoteImages images;
  const path = 'mistakes/123.jpg';

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('focusdeck');
    images = NoteImages(documents: () async => dir);
    file = await images.file(path);
    await file.create(recursive: true);
    await file.writeAsBytes(img.encodeJpg(img.Image(width: 1000, height: 500)));
  });

  tearDownAll(() => dir.delete(recursive: true));

  testWidgets('拖角和边框映射到原图，选用整图会忽略裁剪框', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(navigatorKey: navigator, home: const SizedBox()));
    for (final action in ['确认', '用整图']) {
      final result = navigator.currentState!.push<PhotoCrop>(
        MaterialPageRoute(builder: (_) => PhotoCropPage(file.path)),
      );
      await tester.pump();
      final preview = find.descendant(
        of: find.byType(PhotoCropPage),
        matching: find.byType(RawImage),
      );
      // The engine decodes the file outside the widget test's fake clock.
      for (var i = 0; i < 100 && preview.evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      final rect = tester.getRect(preview);
      expect(rect.width / rect.height, closeTo(2, 0.001));
      await tester.dragFrom(rect.topLeft, Offset(rect.width / 4, rect.height / 5));
      await tester.pump();
      await tester.dragFrom(rect.centerRight, Offset(-rect.width / 10, 0));
      await tester.pump();
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      final crop = (await result)!;
      expect(crop.imageSize, const Size(1000, 500));
      if (action == '确认') {
        expect(crop.bounds.left, closeTo(250, 1));
        expect(crop.bounds.top, closeTo(100, 1));
        expect(crop.bounds.right, closeTo(900, 1));
        expect(crop.bounds.bottom, 500);
      } else {
        expect(crop.isWhole, isTrue);
      }
    }
  });

  testWidgets('错题卡片和全屏缩放共用原文件', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: NotePhoto(images, path, thumbnail: true))),
    );
    await tester.pumpAndSettle();
    final card = tester.widget<Image>(find.byType(Image));
    expect(card.image, FileImage(file));
    expect(card.filterQuality, FilterQuality.high);
    await tester.tap(find.byType(Image));
    await tester.pumpAndSettle();
    final zoom = tester.widget<Image>(
      find.descendant(of: find.byType(InteractiveViewer), matching: find.byType(Image)),
    );
    expect(zoom.image, card.image);
    expect(zoom.filterQuality, FilterQuality.high);
  });
}
