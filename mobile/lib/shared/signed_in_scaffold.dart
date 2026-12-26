import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../routes.dart';
import 'home_tabs.dart';

/// サインイン後の画面の枠。Angular 版のヘッダー（TODO / パスワード変更 / アカウント設定 / メールアドレス / サインアウト）を
/// ドロワーメニューにまとめる。タブの中の画面（HomePage）では、画面下にタブバーも表示する。
class SignedInScaffold extends StatelessWidget {
  const SignedInScaffold({super.key, required this.title, required this.current, required this.body, this.actions});

  final String title;

  /// 表示中の画面（メニューで強調する）
  final String current;
  final Widget body;

  /// ナビゲーションバー右側のボタン
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).auth;
    final tabs = HomeTabScope.maybeOf(context);
    final email = auth.user?.email ?? '';

    void open(String route) {
      Navigator.pop(context); // ドロワーを閉じる
      if (route == current) return;
      final tab = HomeTab.of(route);
      if (tabs != null && tab != null) {
        tabs.select(tab); // タブの中同士なら、画面を作り直さずに切り替える
      } else {
        Routes.go(context, route);
      }
    }

    Future<void> signOut() async {
      Navigator.pop(context);
      await auth.logout();
      if (context.mounted) {
        await Routes.go(context, Routes.signin);
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(title), actions: actions),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: const BoxDecoration(color: Color(0xFF1F2937)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  const Text(
                    'TODO 管理',
                    style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(email, style: const TextStyle(color: Color(0xFFCBD5E1))),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.checklist),
              title: const Text('TODO'),
              selected: current == Routes.todos,
              onTap: () => open(Routes.todos),
            ),
            ListTile(
              leading: const Icon(Icons.key),
              title: const Text('パスワード変更'),
              selected: current == Routes.password,
              onTap: () => open(Routes.password),
            ),
            ListTile(
              leading: const Icon(Icons.manage_accounts),
              title: const Text('アカウント設定'),
              selected: current == Routes.account,
              onTap: () => open(Routes.account),
            ),
            const Divider(),
            ListTile(leading: const Icon(Icons.logout), title: const Text('サインアウト'), onTap: signOut),
          ],
        ),
      ),
      body: body,
      bottomNavigationBar: tabs == null ? null : HomeTabBar(scope: tabs),
    );
  }
}
