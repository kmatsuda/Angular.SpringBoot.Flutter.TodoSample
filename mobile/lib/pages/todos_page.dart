import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../app_scope.dart';
import '../routes.dart';
import '../shared/signed_in_scaffold.dart';
import '../shared/todo_images.dart';
import '../shared/ui.dart';
import '../todo/todo.dart';
import 'image_viewer_page.dart';
import 'todo_edit_page.dart';

/// TODO 一覧画面（サインイン中ユーザーの TODO だけを表示する）。
/// ナビゲーションバーの ＋ で新規追加画面、行をタップで編集画面（[TodoEditPage]）へ移る。
class TodosPage extends StatefulWidget {
  const TodosPage({super.key});

  @override
  State<TodosPage> createState() => _TodosPageState();
}

class _TodosPageState extends State<TodosPage> {
  static final _dateFormat = DateFormat('yyyy/MM/dd HH:mm');

  List<Todo> _todos = [];
  String? _error;
  bool _loading = false;

  TodoService get _service => AppScope.read(context).todos;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Read: 一覧取得
  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final todos = await _service.list();
      if (!mounted) return;
      setState(() {
        _todos = todos;
        _loading = false;
        _error = null;
      });
    } on ApiException catch (e) {
      _handleError(e);
    }
  }

  /// 新規追加・編集画面を開き、保存・削除されたら一覧を読み直す
  Future<void> _openEditor([Todo? todo]) async {
    if (await TodoEditPage.open(context, todo: todo)) {
      await _load();
    }
  }

  /// Update: 完了チェックの切り替え
  Future<void> _toggleCompleted(Todo todo) async {
    try {
      await _service.update(
        todo.id,
        TodoRequest(title: todo.title, description: todo.description, completed: !todo.completed),
      );
      await _load();
    } on ApiException catch (e) {
      _handleError(e);
    }
  }

  /// 画像を表示する。削除したら一覧を読み直す
  Future<void> _openImage(Todo todo, int imageId) async {
    final deleted = await ImageViewerPage.open(
      context,
      image: ServerImage(todoId: todo.id, imageId: imageId, fit: BoxFit.contain),
      onDelete: () => _service.deleteImage(todo.id, imageId),
    );
    if (deleted) await _load();
  }

  void _handleError(ApiException e) {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = e.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SignedInScaffold(
      title: 'TODO 管理',
      current: Routes.todos,
      actions: [IconButton(icon: const Icon(Icons.add), tooltip: '新規追加', onPressed: _openEditor)],
      body: RefreshIndicator(
        onRefresh: _load,
        child: PageBody(
          maxWidth: 960,
          subtitle: const Text('Flutter + Spring Boot + SQLite CRUD サンプル'),
          children: [if (_error != null) MessageBox.alert(_error!), _buildList()],
        ),
      ),
    );
  }

  Widget _buildList() {
    return SectionCard(
      children: [
        Row(
          children: [
            Expanded(
              child: Text('一覧 (${_todos.length} 件)', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            ),
            OutlinedButton(onPressed: _load, child: const Text('再読み込み')),
          ],
        ),
        const SizedBox(height: 8),
        if (_loading && _todos.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Text('読み込み中...'))
        else if (_todos.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'データがありません\n右上の ＋ から追加できます',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF999999)),
            ),
          )
        else
          for (final todo in _todos) _buildItem(todo),
      ],
    );
  }

  Widget _buildItem(Todo todo) {
    return InkWell(
      key: ValueKey(todo.id),
      onTap: () => _openEditor(todo),
      child: Container(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFFEEEEEE))),
        ),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: todo.completed,
              onChanged: (_) => _toggleCompleted(todo),
              semanticLabel: '「${todo.title}」を完了にする',
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  Text(
                    todo.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      decoration: todo.completed ? TextDecoration.lineThrough : null,
                      color: todo.completed ? const Color(0xFF999999) : null,
                    ),
                  ),
                  if (todo.description != null && todo.description!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(todo.description!, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ),
                  if (todo.imageIds.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(
                        spacing: 6,
                        children: [
                          for (final (index, imageId) in todo.imageIds.indexed)
                            PhotoThumbnail(
                              key: ValueKey('image-$imageId'),
                              size: 56,
                              label: '「${todo.title}」の画像 ${index + 1}',
                              onTap: () => _openImage(todo, imageId),
                              child: ServerImage(todoId: todo.id, imageId: imageId, size: 56),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    'ID: ${todo.id}　更新: ${_dateFormat.format(todo.updatedAt)}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF666666)),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Icon(Icons.chevron_right, color: Color(0xFF999999)),
            ),
          ],
        ),
      ),
    );
  }
}
