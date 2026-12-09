import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../app_scope.dart';
import '../routes.dart';
import '../shared/signed_in_scaffold.dart';
import '../shared/ui.dart';
import '../todo/todo.dart';

/// TODO 画面（サインイン中ユーザーの TODO だけを表示・編集する）。
/// Angular 版と同じく、上に登録・編集フォーム、下に一覧を置く。
class TodosPage extends StatefulWidget {
  const TodosPage({super.key});

  @override
  State<TodosPage> createState() => _TodosPageState();
}

class _TodosPageState extends State<TodosPage> {
  static final _dateFormat = DateFormat('yyyy/MM/dd HH:mm');

  final _scroll = ScrollController();
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  bool _completed = false;

  List<Todo> _todos = [];

  /// 編集中の TODO の id（null のときは新規登録モード）
  int? _editingId;
  String? _error;
  bool _loading = false;
  bool _saving = false;

  TodoService get _service => AppScope.read(context).todos;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _title.dispose();
    _description.dispose();
    super.dispose();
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
      });
    } on ApiException catch (e) {
      _handleError(e);
    }
  }

  /// Create / Update: フォーム送信
  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final request = TodoRequest(
      title: _title.text,
      description: _description.text.isEmpty ? null : _description.text,
      completed: _completed,
    );
    final id = _editingId;
    setState(() => _saving = true);
    try {
      if (id == null) {
        await _service.create(request);
      } else {
        await _service.update(id, request);
      }
      if (!mounted) return;
      setState(() => _saving = false);
      _cancelEdit();
      await _load();
    } on ApiException catch (e) {
      if (mounted) setState(() => _saving = false);
      _handleError(e);
    }
  }

  void _startEdit(Todo todo) {
    setState(() {
      _editingId = todo.id;
      _title.text = todo.title;
      _description.text = todo.description ?? '';
      _completed = todo.completed;
    });
    _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  void _cancelEdit() {
    _formKey.currentState?.reset();
    setState(() {
      _editingId = null;
      _title.clear();
      _description.clear();
      _completed = false;
      _error = null;
    });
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

  /// Delete: 削除
  Future<void> _remove(Todo todo) async {
    if (!await confirmDialog(context, '「${todo.title}」を削除しますか？', ok: '削除', danger: true)) return;
    try {
      await _service.delete(todo.id);
      if (_editingId == todo.id) _cancelEdit();
      await _load();
    } on ApiException catch (e) {
      _handleError(e);
    }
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
      body: RefreshIndicator(
        onRefresh: _load,
        child: PageBody(
          controller: _scroll,
          maxWidth: 960,
          subtitle: const Text('Flutter + Spring Boot + SQLite CRUD サンプル'),
          children: [if (_error != null) MessageBox.alert(_error!), _buildForm(), _buildList()],
        ),
      ),
    );
  }

  Widget _buildForm() {
    final editing = _editingId != null;
    return SectionCard(
      title: editing ? '編集 (ID: $_editingId)' : '新規登録',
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
              Row(
                children: [
                  Expanded(
                    child: PrimaryButton(label: editing ? '更新' : '登録', onPressed: _save, busy: _saving),
                  ),
                  if (editing) ...[
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: OutlinedButton(
                        onPressed: _cancelEdit,
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                        child: const Text('キャンセル'),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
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
              'データがありません',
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
    final editing = todo.id == _editingId;
    return Container(
      key: ValueKey(todo.id),
      decoration: BoxDecoration(
        color: editing ? const Color(0xFFFFF8E1) : null,
        border: const Border(bottom: BorderSide(color: Color(0xFFEEEEEE))),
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
                  Padding(padding: const EdgeInsets.only(top: 4), child: Text(todo.description!)),
                const SizedBox(height: 4),
                Text(
                  'ID: ${todo.id}　更新: ${_dateFormat.format(todo.updatedAt)}',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF666666)),
                ),
                Row(
                  children: [
                    TextButton(onPressed: () => _startEdit(todo), child: const Text('編集')),
                    TextButton(
                      onPressed: () => _remove(todo),
                      style: TextButton.styleFrom(foregroundColor: const Color(0xFFC62828)),
                      child: const Text('削除'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
