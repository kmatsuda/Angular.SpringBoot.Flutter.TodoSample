import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../app_scope.dart';
import '../routes.dart';
import '../shared/ui.dart';

/// メールアドレス変更の確認（メールの URL から開く）。ボタンを押して確定する。
class ConfirmEmailPage extends StatefulWidget {
  const ConfirmEmailPage({super.key, required this.token});

  final String? token;

  @override
  State<ConfirmEmailPage> createState() => _ConfirmEmailPageState();
}

enum _State { checking, ready, done, invalid }

class _ConfirmEmailPageState extends State<ConfirmEmailPage> {
  _State _state = _State.checking;
  String _newEmail = '';
  String? _error;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final token = widget.token;
    if (token == null || token.isEmpty) {
      _invalid('URL が正しくありません。メールに記載の URL をそのまま入力してください。');
      return;
    }
    try {
      final email = await AppScope.read(context).auth.checkEmailChange(token);
      if (!mounted) return;
      setState(() {
        _newEmail = email;
        _state = _State.ready;
      });
    } on ApiException catch (e) {
      _invalid(e.message);
    }
  }

  void _invalid(String message) {
    if (!mounted) return;
    setState(() {
      _state = _State.invalid;
      _error = message;
    });
  }

  Future<void> _confirm() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await AppScope.read(context).auth.confirmEmailChange(widget.token!);
      if (!mounted) return;
      setState(() => _state = _State.done);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = AppScope.of(context).auth.user != null;
    return Scaffold(
      appBar: AppBar(title: const Text('メールアドレス変更の確認')),
      body: PageBody(
        children: [
          if (_error != null) MessageBox.alert(_error!),
          SectionCard(
            children: [
              switch (_state) {
                _State.checking => const Paragraph('URL を確認しています...'),
                _State.ready => Paragraph.rich([
                  const TextSpan(text: 'メールアドレスを '),
                  bold(_newEmail),
                  const TextSpan(text: ' に変更します。'),
                ]),
                _State.done => MessageBox.noticeRich([
                  const TextSpan(text: 'メールアドレスを '),
                  bold(_newEmail),
                  const TextSpan(text: ' に変更しました。次回から新しいアドレスでサインインしてください。'),
                ]),
                _State.invalid => const SizedBox.shrink(),
              },
              if (_state == _State.ready) PrimaryButton(label: '変更を確定する', onPressed: _confirm, busy: _submitting),
              if (_state == _State.done || _state == _State.invalid)
                LinkList(
                  links: [
                    if (signedIn)
                      ('TODO 画面へ', () => Routes.go(context, Routes.todos))
                    else
                      ('サインイン画面へ', () => Routes.go(context, Routes.signin)),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
