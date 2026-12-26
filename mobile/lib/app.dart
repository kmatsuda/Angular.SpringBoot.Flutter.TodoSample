import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';
import 'auth/auth_service.dart';
import 'pages/change_password_page.dart';
import 'pages/confirm_email_page.dart';
import 'pages/forgot_password_page.dart';
import 'pages/home_page.dart';
import 'pages/mail_link_page.dart';
import 'pages/server_page.dart';
import 'pages/reset_password_page.dart';
import 'pages/signin_page.dart';
import 'pages/signup_page.dart';
import 'routes.dart';
import 'shared/home_tabs.dart';
import 'shared/mail_link.dart';
import 'startup.dart';
import 'todo/photo_picker.dart';
import 'todo/todo.dart';

/// アプリ全体（Angular 版の app.ts / app.routes.ts に相当）
class TodoApp extends StatefulWidget {
  const TodoApp({super.key, required this.auth, required this.todos, this.photos});

  final AuthService auth;
  final TodoService todos;

  /// 写真アルバム・カメラ（省略時は端末のものを使う。テストでは偽物を渡す）
  final PhotoPicker? photos;

  @override
  State<TodoApp> createState() => _TodoAppState();
}

class _TodoAppState extends State<TodoApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final PhotoPicker _photos = widget.photos ?? DevicePhotoPicker();

  @override
  void initState() {
    super.initState();
    // セッションが切れて再サインインもできなかったら、サインイン画面へ
    widget.auth.onSessionExpired = () {
      _navigatorKey.currentState?.pushNamedAndRemoveUntil(
        Routes.signin,
        (_) => false,
        arguments: const SignInArgs(expired: true),
      );
    };
  }

  Route<void> _route(RouteSettings settings) {
    var name = settings.name ?? Routes.signin;
    final args = settings.arguments;
    // サインインが必要な画面（Angular 版の authGuard）
    if (Routes.signedInOnly.contains(name) && widget.auth.user == null) {
      name = Routes.signin;
    }
    final Widget page = switch (name) {
      Routes.server => ServerPage(args: args is ServerArgs ? args : const ServerArgs()),
      Routes.signup => const SignUpPage(),
      Routes.forgotPassword => const ForgotPasswordPage(),
      Routes.mailLink => MailLinkPage(expected: args is MailLinkKind ? args : null),
      Routes.resetPassword => ResetPasswordPage(token: args as String?),
      Routes.confirmEmail => ConfirmEmailPage(token: args as String?),
      Routes.todos => const HomePage(),
      Routes.password => const ChangePasswordPage(),
      Routes.account => const HomePage(initialTab: HomeTab.account),
      '/' => const StartupPage(),
      _ => SignInPage(args: args is SignInArgs ? args : const SignInArgs()),
    };
    return MaterialPageRoute(
      settings: RouteSettings(name: name, arguments: args),
      builder: (_) => page,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      auth: widget.auth,
      todos: widget.todos,
      photos: _photos,
      child: MaterialApp(
        title: 'TODO 管理',
        navigatorKey: _navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1976D2)),
          scaffoldBackgroundColor: const Color(0xFFF4F5F7),
          appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF1F2937), foregroundColor: Colors.white),
        ),
        initialRoute: '/',
        onGenerateRoute: _route,
      ),
    );
  }
}
