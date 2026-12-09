import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../app_scope.dart';
import '../routes.dart';
import '../shared/ui.dart';
import '../shared/validators.dart';

/// 新規ユーザー登録画面（2 段階。Angular 版の /signup と同じ）
///
/// 1. メールアドレスを入力 → 6 桁の確認コードをメールで送信
/// 2. 確認コードとパスワード（2 回）を入力 → 登録完了・サインインして TODO 画面へ
class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _emailFormKey = GlobalKey<FormState>();
  final _codeFormKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _passwordConfirm = TextEditingController();
  String? _error;
  String? _notice;
  bool _submitting = false;

  /// 確認コードの送信先（送信後に 2 段階目を表示）
  String? _sentTo;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _passwordConfirm.dispose();
    super.dispose();
  }

  /// 1 段階目: 確認コードを送る
  Future<void> _sendCode() async {
    if (!_emailFormKey.currentState!.validate()) return;
    await _send(_email.text.trim());
  }

  /// 確認コードを送り直す（前のコードは使えなくなる）
  Future<void> _resend() async {
    _code.clear();
    await _send(_sentTo!, notice: '確認コードを再送しました。新しいメールに記載のコードを入力してください。');
  }

  Future<void> _send(String email, {String? notice}) async {
    setState(() {
      _submitting = true;
      _error = null;
      _notice = null;
    });
    try {
      await AppScope.read(context).auth.register(email);
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _sentTo = email;
        _notice = notice;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

  /// 2 段階目: 確認コードとパスワードで登録を完了する
  Future<void> _activate() async {
    if (!_codeFormKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
      _notice = null;
    });
    try {
      await AppScope.read(context).auth.activate(_sentTo!, _code.text, _password.text, _passwordConfirm.text);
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

  /// メールアドレスの入力からやり直す
  void _changeEmail() {
    _code.clear();
    _password.clear();
    _passwordConfirm.clear();
    setState(() {
      _sentTo = null;
      _error = null;
      _notice = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final sentTo = _sentTo;
    return Scaffold(
      appBar: AppBar(title: const Text('新規ユーザー登録')),
      body: PageBody(
        children: [
          if (_notice != null) MessageBox.notice(_notice!),
          if (_error != null) MessageBox.alert(_error!),
          SectionCard(
            title: sentTo != null ? '確認コードを入力' : null,
            children: [
              if (sentTo != null) ..._codeStep(sentTo) else ..._emailStep(),
              LinkList(links: [('サインイン画面に戻る', () => Routes.go(context, Routes.signin))]),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _emailStep() {
    return [
      const Paragraph('登録するメールアドレスを入力してください。6 桁の確認コードをお送りします。'),
      Form(
        key: _emailFormKey,
        child: TextFormField(
          controller: _email,
          decoration: fieldDecoration('メールアドレス', hint: '例: taro@example.com'),
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          autocorrect: false,
          onFieldSubmitted: (_) => _sendCode(),
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: emailValidator(),
        ),
      ),
      PrimaryButton(label: '確認コードを送信', onPressed: _sendCode, busy: _submitting),
    ];
  }

  List<Widget> _codeStep(String sentTo) {
    return [
      Paragraph.rich([bold(sentTo), const TextSpan(text: ' 宛てに 6 桁の確認コードを送信しました（有効期限は 30 分です）。')]),
      const Paragraph('確認コードとパスワードを入力して、登録を完了してください。'),
      Form(
        key: _codeFormKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const ValueKey('code'),
                controller: _code,
                decoration: fieldDecoration('確認コード（6 桁）', hint: '123456').copyWith(counterText: ''),
                style: const TextStyle(fontSize: 22, letterSpacing: 8),
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 6,
                textInputAction: TextInputAction.next,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: codeValidator,
              ),
              fieldGap,
              TextFormField(
                key: const ValueKey('password'),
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
                key: const ValueKey('passwordConfirm'),
                controller: _passwordConfirm,
                decoration: fieldDecoration('パスワード（確認のためもう一度）'),
                obscureText: true,
                autofillHints: const [AutofillHints.newPassword],
                onFieldSubmitted: (_) => _activate(),
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: confirmPasswordValidator(() => _password.text),
              ),
              PrimaryButton(label: '登録を完了する', onPressed: _activate, busy: _submitting),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      const Paragraph('メールが届かない場合は、迷惑メールフォルダーをご確認いただくか、確認コードを再送してください。', hint: true),
      OutlinedButton(onPressed: _submitting ? null : _resend, child: const Text('確認コードを再送する')),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: _submitting ? null : _changeEmail, child: const Text('メールアドレスを変更する')),
    ];
  }
}
