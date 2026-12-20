import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

typedef _Corners = ({img.Point tl, img.Point tr, img.Point bl, img.Point br});
typedef _Line = ({double slope, double offset});

// Run in a worker isolate. Estimate geometry on a small copy, then resample
// the original just once for the crop, straightening and enlargement.
Uint8List enhanceQuestion(img.Image source) {
  if (math.min(source.width, source.height) < 16) {
    throw const FormatException('无法解码题目图片');
  }
  final ratio = math.min(1.0, 420 / math.max(source.width, source.height));
  final probe = img.copyResize(
    source,
    width: math.max(2, (source.width * ratio).round()),
    height: math.max(2, (source.height * ratio).round()),
    interpolation: img.Interpolation.average,
  );
  final tones = [for (final p in probe) (255 * p.luminanceNormalized).round()]..sort();
  final white = tones[tones.length * 85 ~/ 100];
  final corners = _paper(probe, white) ?? _textBounds(probe, white);
  img.Point original(img.Point p) => img.Point(
        (p.x / (probe.width - 1)).clamp(0.0, 1.0) * (source.width - 1),
        (p.y / (probe.height - 1)).clamp(0.0, 1.0) * (source.height - 1),
      );
  final tl = original(corners.tl);
  final tr = original(corners.tr);
  final bl = original(corners.bl);
  final br = original(corners.br);
  double length(img.Point a, img.Point b) =>
      math.sqrt(math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2)) + 1;
  final width = math.max(length(tl, tr), length(bl, br));
  final height = math.max(length(tl, bl), length(tr, br));
  final scale = math.min(1.6, math.min(
    2880 / math.max(width, height),
    math.sqrt(5500000 / (width * height)),
  ));
  final page = img.copyRectify(
    source,
    topLeft: tl, topRight: tr, bottomLeft: bl, bottomRight: br,
    interpolation: img.Interpolation.linear,
    toImage: img.Image(
      width: math.max(2, (width * scale).round()),
      height: math.max(2, (height * scale).round()),
    ),
  );
  img.adjustColor(page, contrast: 1.16, brightness: 1.03);
  img.convolution(page, filter: const [0, -1, 0, -1, 8, -1, 0, -1, 0], div: 4);
  return img.encodeJpg(page, quality: 94);
}

// Sample inward from each side. Accept a page edge only when most scans
// agree on a straight transition from a dark surround to light paper.
_Corners? _paper(img.Image probe, int white) {
  if (white < 110 || math.min(probe.width, probe.height) < 48) return null;
  final w = probe.width - 1;
  final h = probe.height - 1;
  _Line? edge({required bool vertical, required bool reverse}) {
    final span = vertical ? h : w;
    final depth = vertical ? w : h;
    final hits = <({int x, int y})>[];
    for (var i = 0; i <= 40; i++) {
      final x = (span * (0.2 + i * 0.015)).round();
      num light(int d) {
        final y = reverse ? depth - d : d;
        return 255 * (vertical ? probe.getPixel(y, x) : probe.getPixel(x, y)).luminanceNormalized;
      }
      if (light(0) > white * 0.68) continue;
      for (var d = 1; d < depth * 0.34; d++) {
        if (light(d) > white * 0.8 && light(d + 2) > white * 0.8) {
          hits.add((x: x, y: reverse ? depth - d : d));
          break;
        }
      }
    }
    if (hits.length < 27) return null;
    double median(List<double> values) => (values..sort())[values.length ~/ 2];
    final half = hits.length ~/ 2;
    final slopes = <double>[];
    for (var i = 0; i < half; i++) {
      final a = hits[i];
      final b = hits[i + half];
      slopes.add((b.y - a.y) / (b.x - a.x));
    }
    final slope = median(slopes);
    final offsets = [for (final p in hits) p.y.toDouble() - slope * p.x];
    final offset = median(offsets);
    final matches = offsets.where((v) => (v - offset).abs() < depth * 0.02 + 1);
    if (slope.abs() > 0.45 || matches.length < 25) return null;
    return (slope: slope, offset: offset);
  }

  final left = edge(vertical: true, reverse: false);
  final right = edge(vertical: true, reverse: true);
  final top = edge(vertical: false, reverse: false);
  final bottom = edge(vertical: false, reverse: true);
  if ([left, right, top, bottom].whereType<_Line>().length < 2) return null;
  img.Point corner(_Line? side, _Line? end, int x, int y) {
    final a = side ?? (slope: 0.0, offset: x.toDouble());
    final b = end ?? (slope: 0.0, offset: y.toDouble());
    final px = (a.offset + a.slope * b.offset) / (1 - a.slope * b.slope);
    return img.Point(px, b.offset + b.slope * px);
  }
  final corners = (
    tl: corner(left, top, 0, 0), tr: corner(right, top, w, 0),
    bl: corner(left, bottom, 0, h), br: corner(right, bottom, w, h),
  );
  if (corners.tr.x - corners.tl.x < w * 0.35 ||
      corners.br.x - corners.bl.x < w * 0.35 ||
      corners.bl.y - corners.tl.y < h * 0.35 ||
      corners.br.y - corners.tr.y < h * 0.35) {
    return null;
  }
  return corners;
}

// On a white background, choose the small rotation that clusters ink most
// clearly into rows. Leave low-confidence photos and dense diagrams intact.
_Corners _textBounds(img.Image probe, int white) {
  final w = probe.width - 1;
  final h = probe.height - 1;
  final ink = [
    for (final p in probe)
      if (255 * p.luminanceNormalized < white - 45) (x: p.x, y: p.y),
  ];
  if (ink.length < 24 || ink.length > w * h * 0.26) {
    return (tl: img.Point(), tr: img.Point(w, 0), bl: img.Point(0, h), br: img.Point(w, h));
  }
  int score(double slope) {
    final rows = List.filled(h + 2 * w + 1, 0);
    for (final p in ink) {
      rows[w + (p.y - p.x * slope).round()]++;
    }
    return rows.fold<int>(0, (sum, n) => sum + n * n);
  }
  var best = score(0) * 1.12;
  var slope = 0.0;
  for (var step = -16; step <= 16; step++) {
    final candidate = math.tan(step * math.pi / 360);
    final value = score(candidate);
    if (value > best) {
      best = value.toDouble();
      slope = candidate;
    }
  }
  final margin = math.max(w, h) * 0.04;
  var left = double.infinity, right = double.negativeInfinity;
  var top = double.infinity, bottom = double.negativeInfinity;
  for (final p in ink) {
    final x = p.x.toDouble() + slope * p.y;
    final y = p.y.toDouble() - slope * p.x;
    left = math.min(left, x - margin);
    right = math.max(right, x + margin);
    top = math.min(top, y - margin);
    bottom = math.max(bottom, y + margin);
  }
  img.Point back(double x, double y) => img.Point(
        (x - slope * y) / (1 + slope * slope),
        (y + slope * x) / (1 + slope * slope),
      );
  return (
    tl: back(left, top), tr: back(right, top),
    bl: back(left, bottom), br: back(right, bottom),
  );
}
