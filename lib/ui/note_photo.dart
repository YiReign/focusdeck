import 'dart:io';

import 'package:flutter/material.dart';

import '../note_images.dart';
import 'design.dart';

class NotePhoto extends StatefulWidget {
  const NotePhoto(this.images, this.path, {super.key, this.thumbnail = false, this.height = 360});

  final NoteImages images;
  final String path;
  final bool thumbnail;
  final double height;

  @override
  State<NotePhoto> createState() => _NotePhotoState();
}

class _NotePhotoState extends State<NotePhoto> {
  late Future<File> _file = widget.images.file(widget.path);

  @override
  void didUpdateWidget(NotePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.path != oldWidget.path) _file = widget.images.file(widget.path);
  }

  Widget _missing() => Center(child: Text('图片无法显示', style: captionStyle));

  void _zoom(File file) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (context) => Scaffold(
        backgroundColor: ink,
        body: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              InteractiveViewer(
                maxScale: 8,
                child: Image(
                  image: ResizeImage(
                    FileImage(file),
                    width: 3200,
                    height: 3200,
                    policy: ResizeImagePolicy.fit,
                  ),
                  fit: BoxFit.contain,
                  semanticLabel: '错题大图，双指缩放',
                  errorBuilder: (_, __, ___) => const Center(
                    child: Text('图片无法显示', style: TextStyle(color: Colors.white)),
                  ),
                ),
              ),
              Positioned(
                top: 12,
                right: 16,
                child: RoundIcon(Icons.close_rounded, '关闭大图', onTap: () => Navigator.pop(context)),
              ),
            ],
          ),
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(15),
      child: ColoredBox(
        color: Colors.white,
        child: SizedBox(
          height: widget.thumbnail ? 144 : widget.height,
          child: FutureBuilder<File>(
            key: ValueKey(widget.path),
            future: _file,
            builder: (context, snapshot) {
              if (snapshot.hasError) return _missing();
              final file = snapshot.data;
              if (file == null) return const SizedBox.shrink();
              return Press(
                onTap: () => _zoom(file),
                label: '放大查看错题图片',
                scale: 0.99,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image(
                      image: ResizeImage(
                        FileImage(file),
                        width: widget.thumbnail ? 720 : 1440,
                        height: widget.thumbnail ? 480 : 1600,
                        policy: ResizeImagePolicy.fit,
                      ),
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => _missing(),
                    ),
                    const Positioned(
                      bottom: 8,
                      right: 8,
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: Color(0xDDF3F6F4),
                        child: Icon(Icons.zoom_in_rounded, size: 19, color: ink),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
