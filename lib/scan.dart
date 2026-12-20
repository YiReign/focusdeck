import 'dart:typed_data';
import 'dart:ui' show Offset, Rect, Size;

import 'package:image/image.dart' as img;

/// Integer pixel edges in the upright image, independent of the screen size.
class PhotoCrop {
  const PhotoCrop(this.imageSize, this.bounds);

  final Size imageSize;
  final Rect bounds;

  bool get isWhole => bounds == (Offset.zero & imageSize);

  void checkSize(int width, int height) {
    if (width != imageSize.width ||
        height != imageSize.height ||
        !bounds.isFinite ||
        bounds.isEmpty ||
        bounds != bounds.intersect(Offset.zero & imageSize)) {
      throw const FormatException('裁剪区域与原图不一致');
    }
  }
}

// The JPEG decoder already applies EXIF and clears the tag. Bake any remaining
// orientation before interpreting the user's selection, never rotate twice.
Uint8List cropQuestion(img.Image decoded, PhotoCrop crop) {
  final source = decoded.exif.imageIfd.hasOrientation ? img.bakeOrientation(decoded) : decoded;
  crop.checkSize(source.width, source.height);
  final area = crop.bounds;
  final page = img.copyCrop(
    source,
    x: area.left.toInt(),
    y: area.top.toInt(),
    width: area.width.toInt(),
    height: area.height.toInt(),
  );
  return enhanceQuestion(page);
}

// Only run on a user-selected crop. Whole photos bypass encoding entirely.
Uint8List enhanceQuestion(img.Image page) {
  // Do not carry over an embedded preview of the uncropped photo.
  page.exif = img.ExifData();
  final adjusted = img.adjustColor(page, contrast: 1.03);
  final sharpened = img.convolution(
    adjusted,
    filter: const [0, -1, 0, -1, 20, -1, 0, -1, 0],
    div: 16,
  );
  return img.encodeJpg(sharpened, quality: 100, chroma: img.JpegChroma.yuv444);
}
