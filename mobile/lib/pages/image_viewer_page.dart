import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../shared/ui.dart';

/// 画像を大きく表示する画面（ピンチで拡大できる）。
/// ナビゲーションバーの削除ボタンで、確認してから [onDelete] を呼んで前の画面へ戻る。
class ImageViewerPage extends StatefulWidget {
  const ImageViewerPage({super.key, required this.image, required this.onDelete, this.title = '画像'});

  final Widget image;
  final String title;

  /// 削除する。サーバーのエラーは [ApiException] で投げる
  final Future<void> Function() onDelete;

  /// 画像を表示する。削除したら true
  static Future<bool> open(
    BuildContext context, {
    required Widget image,
    required Future<void> Function() onDelete,
    String title = '画像',
  }) async {
    final deleted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ImageViewerPage(image: image, onDelete: onDelete, title: title),
      ),
    );
    return deleted ?? false;
  }

  @override
  State<ImageViewerPage> createState() => _ImageViewerPageState();
}

class _ImageViewerPageState extends State<ImageViewerPage> {
  bool _deleting = false;

  Future<void> _delete() async {
    if (!await confirmDialog(context, 'この画像を削除しますか？', ok: 'はい', cancel: 'いいえ', danger: true)) return;
    if (!mounted) return;
    setState(() => _deleting = true);
    try {
      await widget.onDelete();
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _deleting = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          _deleting
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                )
              : IconButton(icon: const Icon(Icons.delete_outline), tooltip: '削除', onPressed: _delete),
        ],
      ),
      body: InteractiveViewer(maxScale: 5, child: SizedBox.expand(child: widget.image)),
    );
  }
}
