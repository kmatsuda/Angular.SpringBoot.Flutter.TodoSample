/// 入力チェック（Angular 版・サーバー側と同じルール）
library;

/// Angular の Validators.email と同じ形式
final _emailPattern = RegExp(
  r"^(?=.{1,254}$)(?=.{1,64}@)[a-zA-Z0-9!#$%&'*+/=?^_`{|}~-]+(?:\.[a-zA-Z0-9!#$%&'*+/=?^_`{|}~-]+)*"
  r'@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*$',
);

/// サーバー側（AuthDtos.PASSWORD_PATTERN）と同じ: 8〜64 文字の半角英数記号で、英字と数字を両方含む
final _passwordPattern = RegExp(r'^(?=.*[A-Za-z])(?=.*\d)[\x21-\x7E]{8,64}$');

const passwordHint = '8〜64文字の半角英数記号で、英字と数字を両方含めてください';

/// メールアドレス。[label] は必須エラーの文言に使う
String? Function(String?) emailValidator({String label = 'メールアドレス', bool checkLength = true}) {
  return (value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return '$labelは必須です';
    if (checkLength && text.length > 254) return 'メールアドレスは254文字以内で入力してください';
    if (!_emailPattern.hasMatch(text)) return 'メールアドレスの形式が正しくありません';
    return null;
  };
}

/// 入力必須
String? Function(String?) requiredValidator(String label) {
  return (value) => (value == null || value.isEmpty) ? '$labelは必須です' : null;
}

/// 新しく設定するパスワード
String? Function(String?) newPasswordValidator(String label) {
  return (value) {
    if (value == null || value.isEmpty) return '$labelは必須です';
    if (!_passwordPattern.hasMatch(value)) return passwordHint;
    return null;
  };
}

/// 確認用パスワード（[original] と同じ値か）
String? Function(String?) confirmPasswordValidator(String Function() original) {
  return (value) {
    if (value == null || value.isEmpty) return '確認用パスワードは必須です';
    if (original().isNotEmpty && value != original()) return 'パスワードと確認用パスワードが一致しません';
    return null;
  };
}

/// 新規登録の確認コード（6 桁の数字。サーバー側の ActivateRequest と同じ）
String? codeValidator(String? value) {
  if (value == null || value.isEmpty) return '確認コードは必須です';
  if (!RegExp(r'^\d{6}$').hasMatch(value)) return '確認コードは6桁の数字で入力してください';
  return null;
}
