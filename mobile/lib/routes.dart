import 'package:material_ui/material_ui.dart';

import 'shared/mail_link.dart';

/// 画面の名前（Angular 版のパスに合わせる）
abstract final class Routes {
  static const server = '/server';
  static const signin = '/signin';
  static const signup = '/signup';
  static const forgotPassword = '/forgot-password';
  static const mailLink = '/mail-link';
  static const resetPassword = '/reset-password';
  static const confirmEmail = '/confirm-email';
  static const todos = '/todos';
  static const password = '/password';
  static const account = '/account';

  /// サインインが必要な画面
  static const signedInOnly = {todos, password, account};

  /// それまでの画面を消して移動する（戻るボタンで戻らない）
  static Future<void> go(BuildContext context, String route, {Object? arguments}) {
    return Navigator.of(context).pushNamedAndRemoveUntil(route, (_) => false, arguments: arguments);
  }

  /// メールの URL の種類に応じた画面へ移動する
  static void openMailLink(BuildContext context, MailLink link) {
    final route = switch (link.kind) {
      MailLinkKind.resetPassword => resetPassword,
      MailLinkKind.confirmEmail => confirmEmail,
    };
    Navigator.of(context).pushReplacementNamed(route, arguments: link.token);
  }
}

/// 接続先設定画面への引数
class ServerArgs {
  const ServerArgs({this.firstTime = false, this.error});

  /// 初回起動（戻る先がない）
  final bool firstTime;

  /// 保存済みの接続先に接続できなかったときの理由
  final String? error;
}

/// サインイン画面への引数（Angular 版のクエリパラメーター expired / withdrawn に相当）
class SignInArgs {
  const SignInArgs({this.expired = false, this.withdrawn = false, this.error});

  final bool expired;
  final bool withdrawn;
  final String? error;
}
