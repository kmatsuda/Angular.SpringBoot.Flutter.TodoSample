/// メールで届く URL の種類
enum MailLinkKind {
  /// パスワード再設定（/reset-password?token=...）
  resetPassword,

  /// メールアドレス変更の確認（/confirm-email?token=...）
  confirmEmail,
}

/// メールに書かれた URL（サーバーは Angular 版の画面の URL を送るので、そこからトークンを取り出す）
class MailLink {
  const MailLink(this.kind, this.token);

  final MailLinkKind kind;
  final String token;

  static final _tokenPattern = RegExp(r'^[A-Za-z0-9_-]+$');

  /// URL（またはトークンだけ）を読み取る。読み取れなければ null。
  /// トークンだけのときは [expected] の種類とみなす。
  static MailLink? parse(String input, {MailLinkKind? expected}) {
    final text = input.trim();
    if (text.isEmpty) {
      return null;
    }
    if (_tokenPattern.hasMatch(text)) {
      return expected == null ? null : MailLink(expected, text);
    }
    final uri = Uri.tryParse(text);
    final token = uri?.queryParameters['token'];
    if (uri == null || token == null || token.isEmpty) {
      return null;
    }
    final page = uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull;
    final kind = switch (page) {
      'reset-password' => MailLinkKind.resetPassword,
      'confirm-email' => MailLinkKind.confirmEmail,
      _ => expected,
    };
    return kind == null ? null : MailLink(kind, token);
  }
}
