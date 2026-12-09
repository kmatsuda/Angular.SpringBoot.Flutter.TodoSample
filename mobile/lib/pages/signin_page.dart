import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../app_scope.dart';
import '../routes.dart';
import '../shared/ui.dart';
import '../shared/validators.dart';

/// サインイン画面
class SignInPage extends StatefulWidget {
  const SignInPage({super.key, this.args = const SignInArgs()});

  final SignInArgs args;

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _error = widget.args.error;
    // 前回サインインしたメールアドレスを入れておく
    AppScope.read(context).auth.savedEmail().then((email) {
      if (mounted && email != null && _email.text.isEmpty) {
        _email.text = email;
      }
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await AppScope.read(context).auth.login(_email.text.trim(), _password.text);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
      return;
    }
    if (!mounted) return;
    TextInput.finishAutofillContext();
    await Routes.go(context, Routes.todos);
  }

  @override
  Widget build(BuildContext context) {
    final server = AppScope.of(context).auth.serverUrl ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('サインイン')),
      body: PageBody(
        children: [
          if (widget.args.withdrawn)
            const MessageBox.notice('退会手続きが完了しました。ご利用ありがとうございました。')
          else if (widget.args.expired)
            const MessageBox.notice('サインインの有効期限が切れたか、別の場所でパスワードが変更されました。もう一度サインインしてください。'),
          if (_error != null) MessageBox.alert(_error!),
          SectionCard(
            children: [
              Form(
                key: _formKey,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _email,
                        decoration: fieldDecoration('メールアドレス'),
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.username, AutofillHints.email],
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        validator: emailValidator(checkLength: false),
                      ),
                      fieldGap,
                      TextFormField(
                        controller: _password,
                        decoration: fieldDecoration('パスワード'),
                        obscureText: true,
                        autofillHints: const [AutofillHints.password],
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submit(),
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        validator: requiredValidator('パスワード'),
                      ),
                      PrimaryButton(label: 'サインイン', onPressed: _submit, busy: _submitting),
                    ],
                  ),
                ),
              ),
              LinkList(
                links: [
                  ('パスワードを忘れた方はこちら', () => Navigator.pushNamed(context, Routes.forgotPassword)),
                  ('新規ユーザー登録はこちら', () => Navigator.pushNamed(context, Routes.signup)),
                  ('メールに届いた URL を入力する', () => Navigator.pushNamed(context, Routes.mailLink)),
                ],
              ),
            ],
          ),
          SectionCard(
            children: [
              Paragraph.rich([const TextSpan(text: '接続先: '), bold(server)], hint: true),
              LinkList(links: [('接続先サーバーを変更する', () => Navigator.pushNamed(context, Routes.server))]),
            ],
          ),
        ],
      ),
    );
  }
}
