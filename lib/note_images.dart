import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import 'scan.dart';

class NoteImages {
  NoteImages({this.documents = getApplicationDocumentsDirectory});

  final Future<Directory> Function() documents;

  // iOS may move the app container. Persist only paths relative to Documents,
  // and never use a picker path or an arbitrary saved path for deletion.
  Future<File> file(String path) async {
    if (!RegExp(r'^mistakes/\d+(-original)?\.[a-z0-9]{1,8}$').hasMatch(path)) {
      throw const FormatException('无效的错题图片路径');
    }
    return File('${(await documents()).path}/$path');
  }

  Future<({String path, bool enhanced})> importPhoto(String source) async {
    final name = 'mistakes/${DateTime.now().microsecondsSinceEpoch}';
    final jpeg = await file('$name.jpg');
    await jpeg.parent.create(recursive: true);
    try {
      final bytes = await _enhanceFile(source);
      await jpeg.writeAsBytes(bytes, flush: true);
      return (path: '$name.jpg', enhanced: true);
    } catch (_) {
      await delete('$name.jpg');
      final suffix = RegExp(r'\.[a-z0-9]{1,8}$').stringMatch(source.toLowerCase());
      final path = '$name-original${suffix ?? '.img'}';
      try {
        await File(source).copy((await file(path)).path);
        return (path: path, enhanced: false);
      } catch (_) {
        await delete(path);
        rethrow;
      }
    }
  }

  Future<String> recognize(String path) async {
    final input = InputImage.fromFilePath((await file(path)).path);
    // The Chinese model also handles Latin. Try the base recognizer if needed.
    for (final script in [TextRecognitionScript.chinese, TextRecognitionScript.latin]) {
      try {
        final recognizer = TextRecognizer(script: script);
        try {
          final result = await recognizer.processImage(input);
          if (result.text.trim().isNotEmpty) return result.text.trim();
        } finally {
          await recognizer.close();
        }
      } catch (_) {
        // An unavailable model must never invalidate a saved photo.
      }
    }
    return '';
  }

  Future<bool> delete(String path) async {
    try {
      final target = await file(path);
      if (await target.exists()) await target.delete();
      return true;
    } catch (_) {
      return false;
    }
  }
}

// Let the platform codec handle orientation and native formats such as HEIC.
// Bound just the working copy, leaving the picked file intact for fallback.
Future<Uint8List> _enhanceFile(String source) async {
  final codec = await ui.instantiateImageCodecWithSize(
    await ui.ImmutableBuffer.fromFilePath(source),
    getTargetSize: (width, height) {
      if (width <= 2560 && height <= 2560) return const ui.TargetImageSize();
      return width > height
          ? const ui.TargetImageSize(width: 2560)
          : const ui.TargetImageSize(height: 2560);
    },
  );
  try {
    final image = (await codec.getNextFrame()).image;
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
      if (data == null) throw const FormatException('无法读取图片');
      return compute(_enhancePixels, (
        width: image.width,
        height: image.height,
        pixels: TransferableTypedData.fromList([data]),
      ));
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

Uint8List _enhancePixels(({int width, int height, TransferableTypedData pixels}) frame) {
  return enhanceQuestion(img.Image.fromBytes(
    width: frame.width,
    height: frame.height,
    bytes: frame.pixels.materialize(),
    numChannels: 4,
  ));
}
