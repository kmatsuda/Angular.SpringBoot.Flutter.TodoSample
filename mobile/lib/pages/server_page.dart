import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../app_scope.dart';
import '../auth/auth_service.dart';
import '../routes.dart';
import '../shared/ui.dart';
import '../startup.dart';

/// 接続先サーバーの設定（初回起動時・サインイン画面から変更するとき）
class ServerPage extends StatefulWidget {
  const ServerPage({super.key, this.args = const ServerArgs()});

  final ServerArgs args;

  @override
  State<ServerPage> createState() => _ServerPageState();
}

class _ServerPageState extends State<ServerPage> {
  final _formKey = GlobalKey<FormState>();
  final _url = TextEditingController();
  String? _error;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _error = widget.args.error;
    final auth = AppScope.read(context).auth;
    _url.text = auth.serverUrl ?? 'http://localhost:8080';
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final url = AuthService.normalizeServerUrl(_url.text)!;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await AppScope.read(context).auth.connect(url);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
      return;
    }
    if (!mounted) return;
    await goAfterConnected(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('接続先サーバーの設定'), automaticallyImplyLeading: !widget.args.firstTime),
      body: PageBody(
        children: [
          if (_error != null) MessageBox.alert(_error!),
          SectionCard(
            children: [
              Paragraph(
                widget.args.firstTime
                    ? 'TODO アプリのサーバー（Spring Boot）の URL を入力してください。接続できると、この端末に保存されます。'
                    : '新しい接続先を入力してください。別のサーバーに変えると、保存してあるサインイン情報は消去されます。',
              ),
              Form(
                key: _formKey,
                child: TextFormField(
                  controller: _url,
                  decoration: fieldDecoration('サーバーの URL', hint: 'http://localhost:8080'),
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  textInputAction: TextInputAction.go,
                  onFieldSubmitted: (_) => _submit(),
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return 'サーバーの URL は必須です';
                    if (AuthService.normalizeServerUrl(value) == null) {
                      return 'URL の形式が正しくありません（例: http://localhost:8080）';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(height: 8),
              const Paragraph(
                '例: iOS シミュレーター・macOS は http://localhost:8080、Android エミュレーターは http://10.0.2.2:8080、'
                '実機は Mac の IP アドレス（http://192.168.x.x:8080）',
                hint: true,
              ),
              PrimaryButton(label: '接続する', onPressed: _submit, busy: _submitting),
            ],
          ),
        ],
      ),
    );
  }
}
