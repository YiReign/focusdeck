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

  Future<({String path, bool cropFailed})> importPhoto(String source, {PhotoCrop? crop}) async {
    final name = 'mistakes/${DateTime.now().microsecondsSinceEpoch}';
    final jpeg = await file('$name.jpg');
    await jpeg.parent.create(recursive: true);
    final shouldCrop = crop != null && !crop.isWhole;
    if (shouldCrop) {
      try {
        final bytes = await compute(_cropFile, (source, crop)) ?? await _cropNative(source, crop);
        await jpeg.writeAsBytes(bytes, flush: true);
        return (path: '$name.jpg', cropFailed: false);
      } catch (_) {
        await delete('$name.jpg');
      }
    }

    // Whole photos and failed crops keep the original encoding and EXIF.
    final suffix = RegExp(r'\.[a-z0-9]{1,8}$').stringMatch(source.toLowerCase());
    final path = '$name-original${suffix ?? '.img'}';
    try {
      await File(source).copy((await file(path)).path);
      return (path: path, cropFailed: shouldCrop);
    } catch (_) {
      await delete(path);
      rethrow;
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

Uint8List? _cropFile((String, PhotoCrop) input) {
  final (source, crop) = input;
  final decoded = img.decodeImage(File(source).readAsBytesSync(), frame: 0);
  return decoded == null ? null : cropQuestion(decoded, crop);
}

// The platform decoder supplies upright pixels, including for native formats
// such as HEIC. Use the intrinsic size for both preview and crop.
Future<ui.Image> loadPhoto(String source) async {
  final codec = await ui.instantiateImageCodecFromBuffer(
    await ui.ImmutableBuffer.fromFilePath(source),
  );
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

Future<Uint8List> _cropNative(String source, PhotoCrop crop) async {
  final image = await loadPhoto(source);
  final area = crop.bounds;
  final TransferableTypedData pixels;
  try {
    crop.checkSize(image.width, image.height);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    if (data == null) throw const FormatException('无法读取图片');
    // Transfer only the selected RGBA rows, avoiding another full-size copy.
    final stride = image.width * 4;
    final start = area.top.toInt() * stride + area.left.toInt() * 4;
    final length = area.width.toInt() * 4;
    pixels = TransferableTypedData.fromList([
      for (var y = 0; y < area.height.toInt(); y++)
        Uint8List.sublistView(data, start + y * stride, start + y * stride + length),
    ]);
  } finally {
    image.dispose();
  }
  return compute(_encodePixels, (area.width.toInt(), area.height.toInt(), pixels));
}

Uint8List _encodePixels((int, int, TransferableTypedData) input) {
  final (width, height, pixels) = input;
  return enhanceQuestion(
    img.Image.fromBytes(width: width, height: height, bytes: pixels.materialize(), numChannels: 4),
  );
}
