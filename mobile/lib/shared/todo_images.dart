import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';

/// サーバーにある TODO の画像。読み込み中はくるくる、失敗したら壊れた画像のアイコンを出す
class ServerImage extends StatefulWidget {
  const ServerImage({super.key, required this.todoId, required this.imageId, this.fit = BoxFit.cover, this.size});

  final int todoId;
  final int imageId;
  final BoxFit fit;

  /// サムネイルのときの一辺（デコードする大きさを抑える）
  final double? size;

  @override
  State<ServerImage> createState() => _ServerImageState();
}

class _ServerImageState extends State<ServerImage> {
  Future<Uint8List>? _bytes;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bytes ??= AppScope.read(context).todos.image(widget.todoId, widget.imageId);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _bytes,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Icon(Icons.broken_image_outlined, color: Color(0xFF999999)));
        }
        final bytes = snapshot.data;
        if (bytes == null) {
          return const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)));
        }
        return MemoryPhoto(bytes, fit: widget.fit, size: widget.size);
      },
    );
  }
}

/// 手元にある画像（まだ保存していない画像・読み込み済みの画像）
class MemoryPhoto extends StatelessWidget {
  const MemoryPhoto(this.bytes, {super.key, this.fit = BoxFit.cover, this.size});

  final Uint8List bytes;
  final BoxFit fit;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final size = this.size;
    return Image.memory(
      bytes,
      fit: fit,
      gaplessPlayback: true,
      cacheWidth: size == null ? null : (size * MediaQuery.devicePixelRatioOf(context)).round(),
      errorBuilder: (_, _, _) => const Center(child: Icon(Icons.broken_image_outlined, color: Color(0xFF999999))),
    );
  }
}

/// 正方形のサムネイル。タップで [onTap]
class PhotoThumbnail extends StatelessWidget {
  const PhotoThumbnail({super.key, required this.child, required this.onTap, this.size = 64, this.label = '画像'});

  final Widget child;
  final VoidCallback onTap;
  final double size;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Container(width: size, height: size, color: const Color(0xFFEEEEEE), child: child),
        ),
      ),
    );
  }
}
