import 'dart:async';
import 'dart:io';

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

  test('从暗色背景裁出纸张，放大并保留题目笔画', () {
    final photo = img.Image(width: 200, height: 160);
    for (var y = 20; y < 140; y++) {
      for (var x = 30; x < 170; x++) {
        final value = (y - 80).abs() <= 2 && x > 50 && x < 150 ? 45 : 230;
        photo.setPixelRgb(x, y, value, value, value);
      }
    }
    final page = img.decodeJpg(enhanceQuestion(photo))!;
    expect(page.width, closeTo(140 * 1.6, 3));
    expect(page.height, closeTo(120 * 1.6, 3));
    expect(page.getPixel(5, 5).luminance, greaterThan(210));
    expect(page.getPixel(page.width ~/ 2, page.height ~/ 2).luminance, lessThan(90));
  });

  test('白底斜行会自动拉直并留出边距', () {
    final photo = img.Image(width: 200, height: 160);
    for (var y = 0; y < 160; y++) {
      for (var x = 0; x < 200; x++) {
        final row = y - (x * 0.1).round();
        final line = (row - 55).abs() <= 2 || (row - 85).abs() <= 2;
        final value = line && x >= 40 && x <= 160 ? 0 : 255;
        photo.setPixelRgb(x, y, value, value, value);
      }
    }
    final page = img.decodeJpg(enhanceQuestion(photo))!;
    int firstInk(int x) {
      for (var y = 0; y < page.height; y++) {
        if (page.getPixel(x, y).luminance < 100) return y;
      }
      throw StateError('笔画被裁掉');
    }
    final left = firstInk(page.width ~/ 4);
    final right = firstInk(page.width * 3 ~/ 4);
    expect(page.height, lessThan(120));
    expect(left, greaterThan(3));
    expect((left - right).abs(), lessThan(4));
  });

  test('无法增强时复制原始字节，只清理应用拥有的副本', () async {
    final dir = await Directory.systemTemp.createTemp('focusdeck');
    addTearDown(() => dir.delete(recursive: true));
    final images = NoteImages(documents: () async => dir);
    final input = await File('${dir.path}/source.heic').writeAsBytes([1, 2, 3]);
    final result = await images.importPhoto(input.path);
    expect(result.enhanced, isFalse);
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
