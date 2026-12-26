import 'package:material_ui/material_ui.dart';

import '../routes.dart';

/// 画面下のタブ
enum HomeTab {
  todos(route: Routes.todos, label: 'TODO 一覧', icon: Icons.checklist),
  account(route: Routes.account, label: 'アカウント設定', icon: Icons.manage_accounts);

  const HomeTab({required this.route, required this.label, required this.icon});

  final String route;
  final String label;
  final IconData icon;

  /// [route] に対応するタブ（タブにない画面なら null）
  static HomeTab? of(String route) => values.where((tab) => tab.route == route).firstOrNull;
}

/// 選択中のタブと切り替え方法を、タブの中の画面へ渡す。
/// タブの外の画面（パスワード変更など）では [maybeOf] が null になる
class HomeTabScope extends InheritedWidget {
  const HomeTabScope({super.key, required this.current, required this.select, required super.child});

  final HomeTab current;
  final ValueChanged<HomeTab> select;

  static HomeTabScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<HomeTabScope>();

  @override
  bool updateShouldNotify(HomeTabScope oldWidget) => current != oldWidget.current;
}

/// 画面下のタブバー（iOS の UITabBar に相当）
class HomeTabBar extends StatelessWidget {
  const HomeTabBar({super.key, required this.scope});

  final HomeTabScope scope;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: scope.current.index,
      onDestinationSelected: (index) => scope.select(HomeTab.values[index]),
      destinations: [for (final tab in HomeTab.values) NavigationDestination(icon: Icon(tab.icon), label: tab.label)],
    );
  }
}
