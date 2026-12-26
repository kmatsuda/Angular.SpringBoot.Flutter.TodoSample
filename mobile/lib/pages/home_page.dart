import 'package:material_ui/material_ui.dart';

import '../shared/home_tabs.dart';
import 'account_page.dart';
import 'todos_page.dart';

/// サインイン後のホーム。「TODO 一覧」と「アカウント設定」を画面下のタブで切り替える（iOS の UITabBarController に相当）。
/// タブバー自体は、メニュー（ドロワー）がバーの上にも重なるよう、各画面の SignedInScaffold が表示する。
class HomePage extends StatefulWidget {
  const HomePage({super.key, this.initialTab = HomeTab.todos});

  final HomeTab initialTab;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late HomeTab _current = widget.initialTab;

  /// スクロール位置はタブごとに持つ（分けないと、ステータスバーのタップで両方のタブが先頭に戻る）
  final _scrollControllers = {for (final tab in HomeTab.values) tab: ScrollController()};

  @override
  void dispose() {
    for (final controller in _scrollControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _select(HomeTab tab) {
    if (tab == _current) return;
    // 隠れるタブの入力欄にキーボードを残さない
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _current = tab);
  }

  @override
  Widget build(BuildContext context) {
    return HomeTabScope(
      current: _current,
      select: _select,
      // IndexedStack は隠れたタブも残すので、切り替えてもスクロール位置や入力中の内容が消えない
      child: IndexedStack(
        index: _current.index,
        children: [
          for (final tab in HomeTab.values)
            PrimaryScrollController(
              controller: _scrollControllers[tab]!,
              child: switch (tab) {
                HomeTab.todos => const TodosPage(),
                HomeTab.account => const AccountPage(),
              },
            ),
        ],
      ),
    );
  }
}
