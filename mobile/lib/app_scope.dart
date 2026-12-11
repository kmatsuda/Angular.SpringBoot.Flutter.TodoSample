import 'package:material_ui/material_ui.dart';

import 'auth/auth_service.dart';
import 'todo/photo_picker.dart';
import 'todo/todo.dart';

/// 画面からサービスを使えるようにする。サインイン状態が変わると、[of] で参照している画面が描き直される。
class AppScope extends InheritedNotifier<AuthService> {
  const AppScope({
    super.key,
    required AuthService auth,
    required this.todos,
    required this.photos,
    required super.child,
  }) : super(notifier: auth);

  final TodoService todos;

  /// 写真アルバム・カメラ
  final PhotoPicker photos;

  AuthService get auth => notifier!;

  /// build の中で使う（サインイン状態の変化で描き直す）
  static AppScope of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  /// initState やボタンの処理の中で使う
  static AppScope read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!;
}
