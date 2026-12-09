import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../app_scope.dart';
import '../routes.dart';
import '../shared/mail_link.dart';
import '../shared/signed_in_scaffold.dart';
import '../shared/ui.dart';
import '../shared/validators.dart';

/// アカウント設定: メールアドレス変更・退会
class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  // ---- メールアドレス変更
  final _emailFormKey = GlobalKey<FormState>();
  final _newEmail = TextEditingController();
  final _emailPassword = TextEditingController();
  String? _emailError;
  String? _emailSentTo;
  bool _emailSubmitting = false;

  // ---- 退会
  final _withdrawFormKey = GlobalKey<FormState>();
  final _withdrawPassword = TextEditingController();
  String? _withdrawError;
  bool _withdrawSubmitting = false;

  @override
  void dispose() {
    _newEmail.dispose();
    _emailPassword.dispose();
    _withdrawPassword.dispose();
    super.dispose();
  }

  Future<void> _changeEmail() async {
    if (!_emailFormKey.currentState!.validate()) return;
    final newEmail = _newEmail.text.trim();
    setState(() {
      _emailSubmitting = true;
      _emailError = null;
      _emailSentTo = null;
    });
    try {
      await AppScope.read(context).auth.requestEmailChange(newEmail, _emailPassword.text);
      if (!mounted) return;
      setState(() {
        _emailSubmitting = false;
        _emailSentTo = newEmail;
      });
      _emailFormKey.currentState!.reset();
      _newEmail.clear();
      _emailPassword.clear();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _emailSubmitting = false;
        _emailError = e.message;
      });
    }
  }

  Future<void> _withdraw() async {
    if (!_withdrawFormKey.currentState!.validate()) return;
    final ok = await confirmDialog(context, '本当に退会しますか？ 登録した TODO はすべて削除され、元に戻せません。', ok: '退会する', danger: true);
    if (!ok || !mounted) return;
    setState(() {
      _withdrawSubmitting = true;
      _withdrawError = null;
    });
    try {
      await AppScope.read(context).auth.withdraw(_withdrawPassword.text);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _withdrawSubmitting = false;
        _withdrawError = e.message;
      });
      return;
    }
    if (!mounted) return;
    await Routes.go(context, Routes.signin, arguments: const SignInArgs(withdrawn: true));
  }

  @override
  Widget build(BuildContext context) {
    final email = AppScope.of(context).auth.user?.email ?? '';
    final sentTo = _emailSentTo;
    return SignedInScaffold(
      title: 'アカウント設定',
      current: Routes.account,
      body: PageBody(
        subtitle: Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: '現在のメールアドレス: '),
              bold(email),
            ],
          ),
        ),
        children: [
          SectionCard(
            title: 'メールアドレスの変更',
            children: [
              if (sentTo != null) ...[
                MessageBox.noticeRich([
                  bold(sentTo),
                  const TextSpan(
                    text:
                        ' に確認メールを送信しました。メールに記載の URL をこのアプリに入力すると変更が完了します（有効期限 24 時間）。'
                        '変更が完了するまでは、現在のメールアドレスでサインインしてください。',
                  ),
                ]),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.pushNamed(context, Routes.mailLink, arguments: MailLinkKind.confirmEmail),
                  child: const Text('メールの URL を入力する'),
                ),
                const SizedBox(height: 12),
              ],
              if (_emailError != null) ...[MessageBox.alert(_emailError!), const SizedBox(height: 12)],
              Form(
                key: _emailFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _newEmail,
                      decoration: fieldDecoration('新しいメールアドレス'),
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      autocorrect: false,
                      textInputAction: TextInputAction.next,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      validator: emailValidator(label: '新しいメールアドレス'),
                    ),
                    fieldGap,
                    TextFormField(
                      controller: _emailPassword,
                      decoration: fieldDecoration('現在のパスワード'),
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      onFieldSubmitted: (_) => _changeEmail(),
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      validator: requiredValidator('現在のパスワード'),
                    ),
                    PrimaryButton(label: '確認メールを送信', onPressed: _changeEmail, busy: _emailSubmitting),
                  ],
                ),
              ),
            ],
          ),
          SectionCard(
            title: '退会',
            children: [
              const Paragraph('退会すると、アカウントと登録した TODO がすべて削除されます。元に戻すことはできません。'),
              if (_withdrawError != null) ...[MessageBox.alert(_withdrawError!), const SizedBox(height: 12)],
              Form(
                key: _withdrawFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _withdrawPassword,
                      decoration: fieldDecoration('現在のパスワード'),
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      validator: requiredValidator('現在のパスワード'),
                    ),
                    const SizedBox(height: 4),
                    CheckboxFormField(
                      label: 'TODO がすべて削除されることを理解しました',
                      validator: (v) => v == true ? null : '確認のためチェックを入れてください',
                    ),
                    DangerButton(label: '退会する', onPressed: _withdraw, busy: _withdrawSubmitting),
                  ],
                ),
              ),
            ],
          ),
          LinkList(links: [('TODO 画面に戻る', () => Routes.go(context, Routes.todos))]),
        ],
      ),
    );
  }
}
