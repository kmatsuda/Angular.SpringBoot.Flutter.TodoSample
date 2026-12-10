import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../app_scope.dart';
import '../shared/ui.dart';
import '../todo/todo.dart';

/// TODO の新規追加・編集画面。
/// [todo] が null なら新規追加、指定されていればその TODO の編集。
/// 保存・削除したら true を返して一覧へ戻る（一覧は読み直す）。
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

  String? _error;
  bool _saving = false;
  bool _deleting = false;

  bool get _editing => widget.todo != null;
  bool get _busy => _saving || _deleting;

  TodoService get _service => AppScope.read(context).todos;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  /// Create / Update: 保存して一覧へ戻る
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
    try {
      final todo = widget.todo;
      if (todo == null) {
        await _service.create(request);
      } else {
        await _service.update(todo.id, request);
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
    }
  }

  /// キャンセル: 保存しなくてよいか確認して一覧へ戻る
  Future<void> _cancel() async {
    if (_busy) return;
    if (!await confirmDialog(context, '保存せずに一覧に戻りますか？\n入力した内容は破棄されます。', ok: '破棄して戻る')) return;
    if (mounted) Navigator.pop(context, false);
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
                      Row(
                        children: [
                          Expanded(
                            child: PrimaryButton(label: '保存', onPressed: _deleting ? null : _save, busy: _saving),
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
                child: DangerButton(label: '削除', onPressed: _saving ? null : _delete, busy: _deleting),
              ),
          ],
        ),
      ),
    );
  }
}
