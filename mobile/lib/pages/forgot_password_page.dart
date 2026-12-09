import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../app_scope.dart';
import '../routes.dart';
import '../shared/mail_link.dart';
import '../shared/ui.dart';
import '../shared/validators.dart';

/// パスワードを忘れたとき: メールアドレスを入力して再設定メールを受け取る
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  String? _error;
  bool _submitting = false;
  String? _sentTo;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final email = _email.text.trim();
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await AppScope.read(context).auth.requestPasswordReset(email);
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _sentTo = email;
      });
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
    final sentTo = _sentTo;
    return Scaffold(
      appBar: AppBar(title: const Text('パスワードの再設定')),
      body: PageBody(
        children: [
          if (_error != null) MessageBox.alert(_error!),
          SectionCard(
            title: sentTo != null ? 'メールを送信しました' : null,
            children: [
              if (sentTo != null) ...[
                Paragraph.rich([bold(sentTo), const TextSpan(text: ' が登録済みであれば、パスワード再設定用の URL をお送りしました。')]),
                const Paragraph('メールに記載の URL をこのアプリに入力し、新しいパスワードを設定してください（URL の有効期限は 1 時間です）。'),
                const Paragraph('メールが届かない場合は、入力したアドレスに誤りがないか、迷惑メールフォルダーに入っていないかをご確認ください。', hint: true),
                PrimaryButton(
                  label: 'メールの URL を入力する',
                  onPressed: () => Navigator.pushNamed(context, Routes.mailLink, arguments: MailLinkKind.resetPassword),
                ),
              ] else ...[
                const Paragraph('登録したメールアドレスを入力してください。パスワード再設定用の URL をお送りします。'),
                Form(
                  key: _formKey,
                  child: TextFormField(
                    controller: _email,
                    decoration: fieldDecoration('メールアドレス'),
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.username],
                    autocorrect: false,
                    onFieldSubmitted: (_) => _submit(),
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    validator: emailValidator(),
                  ),
                ),
                PrimaryButton(label: '再設定メールを送信', onPressed: _submit, busy: _submitting),
              ],
              LinkList(links: [('サインイン画面に戻る', () => Routes.go(context, Routes.signin))]),
            ],
          ),
        ],
      ),
    );
  }
}
