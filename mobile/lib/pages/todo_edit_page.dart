import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../app_scope.dart';
import '../shared/todo_images.dart';
import '../shared/ui.dart';
import '../todo/photo_picker.dart';
import '../todo/todo.dart';
import 'image_viewer_page.dart';

/// 画像の追加方法
enum _PhotoSource { album, camera }

/// TODO の新規追加・編集画面。
/// [todo] が null なら新規追加、指定されていればその TODO の編集。
/// 保存・削除したら true を返して一覧へ戻る（一覧は読み直す）。
///
/// 画像は [maxTodoImages] 枚まで添付できる。追加・削除した画像は「保存」でサーバーに反映する
/// （キャンセルすれば元のまま）。
class TodoEditPage extends StatefulWidget {
  const TodoEditPage({super.key, this.todo});

  final Todo? todo;

  /// 編集画面を開く。保存・削除したら true
  static Future<bool> open(BuildContext context, {Todo? todo}) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => TodoEditPage(todo: todo)));
    return changed ?? false;
  }

  @override
  State<TodoEditPage> createState() => _TodoEditPageState();
}

class _TodoEditPageState extends State<TodoEditPage> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.todo?.title ?? '');
  late final _description = TextEditingController(text: widget.todo?.description ?? '');
  late bool _completed = widget.todo?.completed ?? false;

  /// サーバーに保存済みで、残しておく画像の id
  late final List<int> _savedImages = [...?widget.todo?.imageIds];

  /// 保存で削除する画像の id
  final List<int> _removedImages = [];

  /// 保存で追加する画像
  final List<PickedPhoto> _newImages = [];

  /// 新規追加で TODO だけ作れて画像の送信に失敗したときの TODO の id（もう一度「保存」で作り直さない）
  int? _createdId;

  String? _error;
  bool _saving = false;
  bool _deleting = false;
  bool _picking = false;

  bool get _editing => widget.todo != null;
  bool get _busy => _saving || _deleting || _picking;
  /// サーバー上の TODO の id（新規追加でまだ作っていなければ null）
  int? get _todoId => widget.todo?.id ?? _createdId;
  int get _imageCount => _savedImages.length + _newImages.length;
  int get _remaining => maxTodoImages - _imageCount;

  TodoService get _service => AppScope.read(context).todos;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  /// Create / Update: 保存して（画像の追加・削除も送って）一覧へ戻る
  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final request = TodoRequest(
      title: _title.text,
      description: _description.text.isEmpty ? null : _description.text,
      completed: _completed,
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    // TODO を保存できた後の失敗（画像の送信）か
    var sendingImages = false;
    try {
      final id = _todoId;
      final int todoId;
      if (id == null) {
        todoId = (await _service.create(request)).id;
        _createdId = todoId;
      } else {
        todoId = id;
        await _service.update(todoId, request);
      }
      sendingImages = true;
      // 送れたものから一覧から外す（途中で失敗したら、残りをもう一度「保存」で送れるように）
      while (_removedImages.isNotEmpty) {
        await _service.deleteImage(todoId, _removedImages.first);
        _removedImages.removeAt(0);
      }
      while (_newImages.isNotEmpty) {
        final photo = _newImages.first;
        final imageId = await _service.addImage(todoId, photo.bytes, filename: photo.filename);
        setState(() {
          _newImages.removeAt(0);
          _savedImages.add(imageId);
        });
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = sendingImages ? 'TODO は保存しましたが、画像を保存できませんでした: ${e.message}' : e.message;
      });
    }
  }

  // ---------------------------------------------------------------- 画像

  /// カメラボタン: アルバムかカメラかを選んで画像を追加する
  Future<void> _addImages() async {
    if (_busy || _remaining <= 0) return;
    FocusScope.of(context).unfocus();
    final source = await showDialog<_PhotoSource>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('画像を追加'),
        content: Text('あと $_remaining 枚追加できます。\nどちらから追加しますか？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('キャンセル')),
          TextButton(onPressed: () => Navigator.pop(context, _PhotoSource.album), child: const Text('アルバム')),
          TextButton(onPressed: () => Navigator.pop(context, _PhotoSource.camera), child: const Text('カメラ')),
        ],
      ),
    );
    if (source == null || !mounted) return;
    final photos = AppScope.read(context).photos;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      switch (source) {
        case _PhotoSource.album:
          final picked = await photos.pickFromAlbum(_remaining);
          if (mounted) setState(() => _newImages.addAll(picked.take(_remaining)));
        case _PhotoSource.camera:
          // 撮るたびにカメラを開き直す。上限に達するか、撮らずに閉じたら終わり
          while (mounted && _remaining > 0) {
            final photo = await photos.takePhoto();
            if (photo == null || !mounted) break;
            setState(() => _newImages.add(photo));
          }
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = switch (e.code) {
          'camera_access_denied' => 'カメラへのアクセスが許可されていません。設定アプリで許可してください。',
          'photo_access_denied' => '写真へのアクセスが許可されていません。設定アプリで許可してください。',
          'no_available_camera' => 'この端末ではカメラを使えません。',
          _ => '画像を読み込めませんでした（${e.message ?? e.code}）',
        };
      });
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  /// 保存済みの画像を表示する。削除は「保存」で反映する
  Future<void> _openSavedImage(int imageId) async {
    final todoId = _todoId!;
    await ImageViewerPage.open(
      context,
      image: ServerImage(todoId: todoId, imageId: imageId, fit: BoxFit.contain),
      onDelete: () async => setState(() {
        _savedImages.remove(imageId);
        _removedImages.add(imageId);
      }),
    );
  }

  /// まだ保存していない画像を表示する
  Future<void> _openNewImage(PickedPhoto photo) async {
    await ImageViewerPage.open(
      context,
      image: MemoryPhoto(photo.bytes, fit: BoxFit.contain),
      onDelete: () async => setState(() => _newImages.remove(photo)),
    );
  }

  /// キャンセル: 保存しなくてよいか確認して一覧へ戻る
  Future<void> _cancel() async {
    if (_busy) return;
    if (!await confirmDialog(context, '保存せずに一覧に戻りますか？\n入力した内容は破棄されます。', ok: '破棄して戻る')) return;
    // 新規追加で TODO だけ作れていたら、一覧は読み直す
    if (mounted) Navigator.pop(context, _createdId != null);
  }

  /// Delete: 削除してよいか確認して一覧へ戻る
  Future<void> _delete() async {
    final todo = widget.todo!;
    if (!await confirmDialog(context, '「${todo.title}」を削除しますか？', ok: '削除', danger: true)) return;
    if (!mounted) return;
    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      await _service.delete(todo.id);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _deleting = false;
        _error = e.message;
      });
    }
  }

  /// 画像のサムネイルとカメラボタン
  Widget _buildImages() {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('画像 ($_imageCount / $maxTodoImages)', style: const TextStyle(fontSize: 13, color: Color(0xFF666666))),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final (index, imageId) in _savedImages.indexed)
                PhotoThumbnail(
                  key: ValueKey('saved-$imageId'),
                  label: '画像 ${index + 1}',
                  onTap: () => _openSavedImage(imageId),
                  child: ServerImage(todoId: _todoId!, imageId: imageId, size: 64),
                ),
              for (final (index, photo) in _newImages.indexed)
                PhotoThumbnail(
                  key: ObjectKey(photo),
                  label: '画像 ${_savedImages.length + index + 1}（未保存）',
                  onTap: () => _openNewImage(photo),
                  child: MemoryPhoto(photo.bytes, size: 64),
                ),
              SizedBox(
                width: 64,
                height: 64,
                child: _picking
                    ? const Center(
                        child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    : IconButton.outlined(
                        icon: const Icon(Icons.photo_camera_outlined),
                        tooltip: '画像を追加',
                        onPressed: _busy || _remaining <= 0 ? null : _addImages,
                        style: IconButton.styleFrom(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                        ),
                      ),
              ),
            ],
          ),
          if (_newImages.isNotEmpty || _removedImages.isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('画像の追加・削除は「保存」で反映されます', style: TextStyle(fontSize: 12, color: Color(0xFF666666))),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 戻るボタン・スワイプで戻るときもキャンセルと同じく確認する
    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_editing ? 'TODO 編集' : 'TODO 新規追加'),
          leading: IconButton(icon: const Icon(Icons.close), tooltip: 'キャンセル', onPressed: _cancel),
        ),
        body: PageBody(
          maxWidth: 960,
          children: [
            if (_error != null) MessageBox.alert(_error!),
            SectionCard(
              title: _editing ? '編集 (ID: ${widget.todo!.id})' : '新規追加',
              children: [
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _title,
                        decoration: fieldDecoration('タイトル *', hint: '例: 牛乳を買う'),
                        textInputAction: TextInputAction.next,
                        autofocus: !_editing,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        validator: (value) {
                          if (value == null || value.isEmpty) return 'タイトルは必須です';
                          if (value.length > 100) return 'タイトルは100文字以内で入力してください';
                          return null;
                        },
                      ),
                      fieldGap,
                      TextFormField(
                        controller: _description,
                        decoration: fieldDecoration('説明', hint: '任意'),
                        minLines: 3,
                        maxLines: 6,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        validator: (value) => (value?.length ?? 0) > 1000 ? '説明は1000文字以内で入力してください' : null,
                      ),
                      CheckboxListTile(
                        value: _completed,
                        onChanged: (v) => setState(() => _completed = v ?? false),
                        title: const Text('完了'),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                      ),
                      _buildImages(),
                      Row(
                        children: [
                          Expanded(
                            child: PrimaryButton(
                              label: '保存',
                              onPressed: _deleting || _picking ? null : _save,
                              busy: _saving,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: OutlinedButton(
                              onPressed: _busy ? null : _cancel,
                              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                              child: const Text('キャンセル'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_editing)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: DangerButton(label: '削除', onPressed: _saving || _picking ? null : _delete, busy: _deleting),
              ),
          ],
        ),
      ),
    );
  }
}
