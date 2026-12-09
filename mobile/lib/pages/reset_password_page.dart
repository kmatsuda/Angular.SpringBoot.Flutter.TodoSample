import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../app_scope.dart';
import '../routes.dart';
import '../shared/ui.dart';
import '../shared/validators.dart';

/// パスワード再設定メールの URL から開く画面（Angular 版の /reset-password）。
/// 新しいパスワードを 2 回入力 → 完了後 TODO 画面へ
class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key, required this.token});

  final String? token;

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

enum _State { checking, ready, invalid }

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _passwordConfirm = TextEditingController();
  _State _state = _State.checking;
  String _email = '';
  String? _error;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  @override
  void dispose() {
    _password.dispose();
    _passwordConfirm.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final token = widget.token;
    if (token == null || token.isEmpty) {
      _invalid('URL が正しくありません。メールに記載の URL をそのまま入力してください。');
      return;
    }
    final auth = AppScope.read(context).auth;
    try {
      final email = await auth.checkPasswordReset(token);
      if (!mounted) return;
      setState(() {
        _email = email;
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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = AppScope.read(context).auth;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await auth.resetPassword(widget.token!, _password.text, _passwordConfirm.text);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
      return;
    }
    if (!mounted) return;
    await Routes.go(context, Routes.todos);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('新しいパスワードの設定')),
      body: PageBody(
        children: [
          if (_error != null) MessageBox.alert(_error!),
          SectionCard(
            children: switch (_state) {
              _State.checking => const [Paragraph('URL を確認しています...')],
              _State.invalid => [
                LinkList(
                  links: [
                    ('パスワードの再設定をやり直す', () => Navigator.pushReplacementNamed(context, Routes.forgotPassword)),
                    ('サインイン画面へ', () => Routes.go(context, Routes.signin)),
                  ],
                ),
              ],
              _State.ready => [
                Paragraph.rich([
                  bold(_email),
                  const TextSpan(text: ' の新しいパスワードを設定してください。設定すると、他のブラウザや端末でのサインインは解除されます。'),
                ]),
                Form(
                  key: _formKey,
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _password,
                          decoration: fieldDecoration('パスワード', helper: passwordHint),
                          obscureText: true,
                          autofillHints: const [AutofillHints.newPassword],
                          textInputAction: TextInputAction.next,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          validator: newPasswordValidator('パスワード'),
                        ),
                        fieldGap,
                        TextFormField(
                          controller: _passwordConfirm,
                          decoration: fieldDecoration('パスワード（確認のためもう一度）'),
                          obscureText: true,
                          autofillHints: const [AutofillHints.newPassword],
                          onFieldSubmitted: (_) => _submit(),
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          validator: confirmPasswordValidator(() => _password.text),
                        ),
                        PrimaryButton(label: 'パスワードを再設定する', onPressed: _submit, busy: _submitting),
                      ],
                    ),
                  ),
                ),
              ],
            },
          ),
        ],
      ),
    );
  }
}
