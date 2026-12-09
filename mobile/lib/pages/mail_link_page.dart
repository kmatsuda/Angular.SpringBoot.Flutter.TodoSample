import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../routes.dart';
import '../shared/mail_link.dart';
import '../shared/ui.dart';

/// メールに届いた URL を入力する画面（Flutter 版だけの画面）。
/// サーバーが送るメールの URL は Angular 版の画面を指すので、ここで貼り付けてもらい、
/// URL からトークンと用途（パスワード再設定 / メールアドレス変更）を読み取って該当の画面を開く。
/// （新規登録は 6 桁の確認コードを新規登録画面で入力するので、ここでは扱わない）
class MailLinkPage extends StatefulWidget {
  const MailLinkPage({super.key, this.expected});

  /// トークンだけが入力されたときに使う用途
  final MailLinkKind? expected;

  @override
  State<MailLinkPage> createState() => _MailLinkPageState();
}

class _MailLinkPageState extends State<MailLinkPage> {
  final _formKey = GlobalKey<FormState>();
  final _url = TextEditingController();

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) {
      _url.text = data!.text!.trim();
      _formKey.currentState?.validate();
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Routes.openMailLink(context, MailLink.parse(_url.text, expected: widget.expected)!);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('メールの URL を入力')),
      body: PageBody(
        children: [
          SectionCard(
            children: [
              const Paragraph('メールに記載されている URL をコピーして、下の欄に貼り付けてください。'),
              Form(
                key: _formKey,
                child: TextFormField(
                  controller: _url,
                  decoration: fieldDecoration('メールに記載の URL', hint: 'http://localhost:4200/reset-password?token=...'),
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  minLines: 2,
                  maxLines: 4,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return 'URL は必須です';
                    if (MailLink.parse(value, expected: widget.expected) == null) {
                      return 'URL が正しくありません。メールに記載の URL をそのまま貼り付けてください。';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _paste,
                icon: const Icon(Icons.content_paste),
                label: const Text('クリップボードから貼り付け'),
              ),
              PrimaryButton(label: '次へ', onPressed: _submit),
            ],
          ),
        ],
      ),
    );
  }
}
