import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:focusdeck/deck.dart';
import 'package:focusdeck/note_images.dart';
import 'package:focusdeck/scan.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

class _TestImages extends NoteImages {
  _TestImages(Directory directory) : super(documents: () async => directory);

  final deleted = Completer<String>();

  @override
  Future<bool> delete(String path) async {
    final ok = await super.delete(path);
    if (ok && !deleted.isCompleted) deleted.complete(path);
    return ok;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('整图不重编码，保留原始分辨率和 EXIF', () async {
    final dir = await Directory.systemTemp.createTemp('focusdeck');
    addTearDown(() => dir.delete(recursive: true));
    final images = NoteImages(documents: () async => dir);
    final photo = img.Image(width: 4096, height: 128)..exif.imageIfd.orientation = 6;
    final bytes = img.encodeJpg(photo);
    final input = await File('${dir.path}/source.jpg').writeAsBytes(bytes);
    const whole = PhotoCrop(Size(128, 4096), Rect.fromLTWH(0, 0, 128, 4096));
    for (final crop in [null, whole]) {
      final result = await images.importPhoto(input.path, crop: crop);
      expect(result.cropFailed, isFalse);
      expect(await (await images.file(result.path)).readAsBytes(), bytes);
    }
  });

  test('裁剪保留原始像素尺寸和单像素笔画', () {
    final photo = img.Image(width: 4096, height: 96);
    for (var x = 0; x < photo.width; x++) {
      photo.setPixelRgb(x, 50, 255, 255, 255);
    }
    const crop = PhotoCrop(Size(4096, 96), Rect.fromLTWH(71, 10, 3900, 80));
    final page = img.decodeJpg(cropQuestion(photo, crop))!;
    expect((page.width, page.height), (3900, 80));
    for (final x in [0, 1500, 3899]) {
      expect(page.getPixel(x, 39).luminance, lessThan(5));
      expect(page.getPixel(x, 40).luminance, greaterThan(250));
      expect(page.getPixel(x, 41).luminance, lessThan(5));
    }
  });

  test('按 EXIF 旋转后的预览坐标裁剪，保存后不会再次旋转', () async {
    final dir = await Directory.systemTemp.createTemp('focusdeck');
    addTearDown(() => dir.delete(recursive: true));
    final images = NoteImages(documents: () async => dir);
    final photo = img.Image(width: 120, height: 80)..exif.imageIfd.orientation = 6;
    for (var y = 0; y < 40; y++) {
      for (var x = 0; x < 60; x++) {
        photo.setPixelRgb(x, y, 255, 255, 255);
      }
    }
    final input = await File('${dir.path}/source.jpg').writeAsBytes(img.encodeJpg(photo));
    final preview = await loadPhoto(input.path);
    addTearDown(preview.dispose);
    expect((preview.width, preview.height), (80, 120));
    const crop = PhotoCrop(Size(80, 120), Rect.fromLTWH(20, 10, 60, 40));
    final result = await images.importPhoto(input.path, crop: crop);
    expect(result.cropFailed, isFalse);
    final bytes = await (await images.file(result.path)).readAsBytes();
    for (final jpeg in [bytes, cropQuestion(photo, crop)]) {
      final page = img.decodeJpg(jpeg)!;
      expect((page.width, page.height), (60, 40));
      expect(page.getPixel(5, 20).luminance, lessThan(10));
      expect(page.getPixel(35, 20).luminance, greaterThan(245));
    }

    const mismatch = PhotoCrop(Size(120, 80), Rect.fromLTWH(20, 10, 60, 40));
    final fallback = await images.importPhoto(input.path, crop: mismatch);
    expect(fallback.cropFailed, isTrue);
    expect(await (await images.file(fallback.path)).readAsBytes(), await input.readAsBytes());
  });

  test('无法裁剪时复制原始字节，只清理应用拥有的副本', () async {
    final dir = await Directory.systemTemp.createTemp('focusdeck');
    addTearDown(() => dir.delete(recursive: true));
    final images = NoteImages(documents: () async => dir);
    final input = await File('${dir.path}/source.heic').writeAsBytes([1, 2, 3]);
    const crop = PhotoCrop(Size(80, 120), Rect.fromLTWH(20, 10, 60, 40));
    final result = await images.importPhoto(input.path, crop: crop);
    expect(result.cropFailed, isTrue);
    expect(result.path, startsWith('mistakes/'));
    final copy = await images.file(result.path);
    expect(await copy.readAsBytes(), await input.readAsBytes());
    expect(await images.delete(result.path), isTrue);
    expect(await copy.exists(), isFalse);
    expect(await images.delete(input.path), isFalse);
    expect(await images.delete('mistakes/../source.heic'), isFalse);
    expect(await input.exists(), isTrue);
  });

  for (final action in ['删除错题', '跳过记录', '退出草稿']) {
    test('${action}时清理图片', () async {
      final dir = await Directory.systemTemp.createTemp('focusdeck');
      addTearDown(() => dir.delete(recursive: true));
      final images = _TestImages(dir);
      const path = 'mistakes/456.jpg';
      final file = await images.file(path);
      await file.create(recursive: true);
      SharedPreferences.setMockInitialValues({});
      final deck = Deck(await SharedPreferences.getInstance(), images: images);
      addTearDown(deck.dispose);
      if (action == '删除错题') {
        deck.addNote('英语', '', imagePath: path);
        expect(deck.notes.first.imagePath, path);
        deck.removeNote(deck.notes.first);
      } else {
        deck.start();
        deck.finishFocus();
        deck.setDraftImage(path);
        if (action == '跳过记录') {
          deck.startRest(saveNote: false);
        } else {
          deck.leave();
        }
      }
      expect(await images.deleted.future.timeout(const Duration(seconds: 3)), path);
      expect(await file.exists(), isFalse);
    });
  }
}
