import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../note_images.dart';
import '../scan.dart';
import 'design.dart';

class PhotoCropPage extends StatefulWidget {
  const PhotoCropPage(this.path, {super.key});

  final String path;

  @override
  State<PhotoCropPage> createState() => _PhotoCropPageState();
}

class _PhotoCropPageState extends State<PhotoCropPage> {
  ui.Image? _image;
  bool _failed = false;
  Size _size = Size.zero;
  Rect _selection = Rect.zero;

  // Keep the selection in upright source pixels across viewport changes.
  Alignment? _handle;
  late Offset _start;
  late Rect _initial;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final image = await loadPhoto(widget.path);
      if (!mounted) {
        image.dispose();
        return;
      }
      setState(() {
        _image = image;
        _size = Size(image.width.toDouble(), image.height.toDouble());
        _selection = Offset.zero & _size;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  void _begin(Offset position, Rect frame) {
    _handle = null;
    if (!frame.inflate(24).contains(position)) return;
    double edge(double p, double low, double high) {
      final radius = math.min(24.0, (high - low) / 3);
      if ((p - low).abs() <= radius) return -1;
      if ((p - high).abs() <= radius) return 1;
      return 0;
    }

    _handle = Alignment(
      edge(position.dx, frame.left, frame.right),
      edge(position.dy, frame.top, frame.bottom),
    );
    _initial = _selection;
    _start = position;
  }

  void _drag(Offset position, double scale) {
    final handle = _handle;
    if (handle == null) return;
    final delta = (position - _start) / scale;
    final r = _initial;
    if (handle == Alignment.center) {
      final dx = clampDouble(delta.dx, -r.left, _size.width - r.right);
      final dy = clampDouble(delta.dy, -r.top, _size.height - r.bottom);
      setState(() => _selection = r.shift(Offset(dx, dy)));
      return;
    }
    final minWidth = math.min(44 / scale, r.width);
    final minHeight = math.min(44 / scale, r.height);
    setState(() {
      _selection = Rect.fromLTRB(
        handle.x < 0 ? clampDouble(r.left + delta.dx, 0, r.right - minWidth) : r.left,
        handle.y < 0 ? clampDouble(r.top + delta.dy, 0, r.bottom - minHeight) : r.top,
        handle.x > 0 ? clampDouble(r.right + delta.dx, r.left + minWidth, _size.width) : r.right,
        handle.y > 0 ? clampDouble(r.bottom + delta.dy, r.top + minHeight, _size.height) : r.bottom,
      );
    });
  }

  void _confirm({bool whole = false}) {
    final area = whole
        ? Offset.zero & _size
        : Rect.fromLTRB(
            _selection.left.floorToDouble(),
            _selection.top.floorToDouble(),
            _selection.right.ceilToDouble(),
            _selection.bottom.ceilToDouble(),
          );
    Navigator.pop(context, PhotoCrop(_size, area));
  }

  Widget _preview() {
    if (_failed) return Center(child: Text('无法预览，可直接使用整图', style: bodyStyle));
    if (_image == null) return const Center(child: CircularProgressIndicator(color: pine));
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Offset.zero & constraints.biggest;
        final room = viewport.deflate(gutter);
        if (room.isEmpty) return const SizedBox.shrink();
        final fit = applyBoxFit(BoxFit.contain, _size, room.size);
        final photo = Alignment.center.inscribe(fit.destination, room);
        final scale = photo.width / _size.width;
        final frame = Rect.fromPoints(
          photo.topLeft + _selection.topLeft * scale,
          photo.topLeft + _selection.bottomRight * scale,
        );
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onPanStart: (event) => _begin(event.localPosition, frame),
          onPanUpdate: (event) => _drag(event.localPosition, scale),
          child: CustomPaint(
            foregroundPainter: _FramePainter(photo, frame),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fromRect(
                  rect: photo,
                  child: RawImage(
                    image: _image,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: paper,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(gutter, 12, gutter, 0),
              child: Heading(
                '裁剪错题',
                trailing: RoundIcon(
                  Icons.close_rounded,
                  '取消裁剪',
                  onTap: () => Navigator.pop(context),
                ),
              ),
            ),
            Expanded(child: _preview()),
            Padding(
              padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 12),
              child: Glass(
                floating: true,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Text('拖动四边或四角裁剪，拖动框内移动', style: captionStyle),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ActionButton(
                              '用整图',
                              compact: true,
                              secondary: true,
                              onTap: () => _confirm(whole: true),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ActionButton(
                              '确认',
                              compact: true,
                              onTap: _image == null ? null : _confirm,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FramePainter extends CustomPainter {
  const _FramePainter(this.photo, this.frame);

  final Rect photo;
  final Rect frame;

  @override
  void paint(Canvas canvas, Size size) {
    final shade = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(photo)
      ..addRect(frame);
    canvas.drawPath(shade, Paint()..color = const Color(0x94142B29));
    final border = Paint()..style = PaintingStyle.stroke;
    canvas.drawRect(
      frame,
      border
        ..color = Colors.white
        ..strokeWidth = 4,
    );
    canvas.drawRect(
      frame,
      border
        ..color = pine
        ..strokeWidth = 2,
    );
    final fill = Paint()..color = pine;
    for (final point in [
      frame.topLeft,
      frame.topCenter,
      frame.topRight,
      frame.centerRight,
      frame.bottomRight,
      frame.bottomCenter,
      frame.bottomLeft,
      frame.centerLeft,
    ]) {
      canvas.drawCircle(point, 6, fill);
      canvas.drawCircle(point, 6, border..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_FramePainter oldDelegate) =>
      oldDelegate.photo != photo || oldDelegate.frame != frame;
}
