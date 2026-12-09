import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../app_scope.dart';
import '../routes.dart';
import '../shared/signed_in_scaffold.dart';
import '../shared/ui.dart';
import '../shared/validators.dart';

/// パスワード変更画面
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;
  bool _done = false;
  bool _submitting = false;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
      _done = false;
    });
    try {
      await AppScope.read(context).auth.changePassword(_current.text, _new.text, _confirm.text);
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _done = true;
      });
      _formKey.currentState!.reset();
      _current.clear();
      _new.clear();
      _confirm.clear();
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
    return SignedInScaffold(
      title: 'パスワード変更',
      current: Routes.password,
      body: PageBody(
        children: [
          if (_done) const MessageBox.notice('パスワードを変更しました。次回から新しいパスワードでサインインしてください。'),
          if (_error != null) MessageBox.alert(_error!),
          SectionCard(
            children: [
              Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _current,
                      decoration: fieldDecoration('現在のパスワード'),
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      textInputAction: TextInputAction.next,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      validator: requiredValidator('現在のパスワード'),
                    ),
                    fieldGap,
                    TextFormField(
                      controller: _new,
                      decoration: fieldDecoration('新しいパスワード', helper: passwordHint),
                      obscureText: true,
                      autofillHints: const [AutofillHints.newPassword],
                      textInputAction: TextInputAction.next,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      validator: newPasswordValidator('新しいパスワード'),
                    ),
                    fieldGap,
                    TextFormField(
                      controller: _confirm,
                      decoration: fieldDecoration('新しいパスワード（確認のためもう一度）'),
                      obscureText: true,
                      autofillHints: const [AutofillHints.newPassword],
                      onFieldSubmitted: (_) => _submit(),
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      validator: confirmPasswordValidator(() => _new.text),
                    ),
                    PrimaryButton(label: '変更する', onPressed: _submit, busy: _submitting),
                  ],
                ),
              ),
              LinkList(links: [('TODO 画面に戻る', () => Routes.go(context, Routes.todos))]),
            ],
          ),
        ],
      ),
    );
  }
}
