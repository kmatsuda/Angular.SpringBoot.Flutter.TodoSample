import 'package:material_ui/material_ui.dart';

import 'api/api_client.dart';
import 'app_scope.dart';
import 'auth/auth_service.dart';
import 'routes.dart';

/// 接続できた後の移動先: 保存済みの認証情報でサインインできれば TODO 画面、できなければサインイン画面
Future<void> goAfterConnected(BuildContext context) async {
  final auth = AppScope.read(context).auth;
  final result = await auth.autoSignIn();
  if (!context.mounted) return;
  switch (result) {
    case AutoSignInResult.signedIn:
      await Routes.go(context, Routes.todos);
    case AutoSignInResult.failed:
      await Routes.go(context, Routes.signin, arguments: SignInArgs(error: auth.autoSignInError));
    case AutoSignInResult.noCredentials:
      await Routes.go(context, Routes.signin);
  }
}

/// 起動画面。接続先が未設定なら設定画面、設定済みなら接続を確かめてサインインへ進む
class StartupPage extends StatefulWidget {
  const StartupPage({super.key});

  @override
  State<StartupPage> createState() => _StartupPageState();
}

class _StartupPageState extends State<StartupPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final auth = AppScope.read(context).auth;
    final url = await auth.loadSavedServer();
    if (!mounted) return;
    if (url == null) {
      await Routes.go(context, Routes.server, arguments: const ServerArgs(firstTime: true));
      return;
    }
    try {
      await auth.checkConnection();
    } on ApiException catch (e) {
      if (!mounted) return;
      await Routes.go(context, Routes.server, arguments: ServerArgs(firstTime: true, error: e.message));
      return;
    }
    if (!mounted) return;
    await goAfterConnected(context);
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [CircularProgressIndicator(), SizedBox(height: 16), Text('サーバーに接続しています...')],
        ),
      ),
    );
  }
}
