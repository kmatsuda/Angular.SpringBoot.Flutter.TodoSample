import 'package:material_ui/material_ui.dart';

/// 画面共通の部品（Angular 版の styles.css に相当）

const _bold = TextStyle(fontWeight: FontWeight.bold);

/// 太字の部分を含む文章
TextSpan bold(String text) => TextSpan(text: text, style: _bold);

/// 画面の本体。縦にスクロールし、幅を [maxWidth] までにする
class PageBody extends StatelessWidget {
  const PageBody({super.key, this.subtitle, required this.children, this.maxWidth = 440, this.controller});

  final Widget? subtitle;
  final List<Widget> children;
  final double maxWidth;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      // 指で画面をスクロールし始めたらキーボードを閉じる（入力した内容はそのまま）。
      // 内容が画面より短くて実際には動かないときも閉じられるよう、ドラッグの開始で判断する
      child: NotificationListener<ScrollStartNotification>(
        onNotification: (n) {
          if (n.dragDetails != null) FocusManager.instance.primaryFocus?.unfocus();
          return false;
        },
        child: SingleChildScrollView(
          controller: controller,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: DefaultTextStyle.merge(
                        style: const TextStyle(color: Color(0xFF666666)),
                        child: subtitle!,
                      ),
                    ),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 白いカード（Angular 版の .card）
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, required this.children, this.color});

  final String? title;
  final List<Widget> children;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(top: 16),
      color: color ?? Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: Color(0xFFDDDDDD)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(title!, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              ),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// 段落（カード内の説明文）
class Paragraph extends StatelessWidget {
  const Paragraph(this.text, {super.key, this.hint = false}) : spans = null;

  const Paragraph.rich(this.spans, {super.key, this.hint = false}) : text = null;

  final String? text;
  final List<InlineSpan>? spans;
  final bool hint;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(height: 1.6, color: hint ? const Color(0xFF666666) : null, fontSize: hint ? 13 : null);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: spans == null ? Text(text!, style: style) : Text.rich(TextSpan(children: spans), style: style),
    );
  }
}

/// エラー（赤）・お知らせ（緑）の枠
class MessageBox extends StatelessWidget {
  const MessageBox.alert(this.message, {super.key}) : spans = null, _alert = true;

  const MessageBox.notice(this.message, {super.key}) : spans = null, _alert = false;

  const MessageBox.noticeRich(this.spans, {super.key}) : message = null, _alert = false;

  final String? message;
  final List<InlineSpan>? spans;
  final bool _alert;

  @override
  Widget build(BuildContext context) {
    final fg = _alert ? const Color(0xFFA12622) : const Color(0xFF1B5E20);
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _alert ? const Color(0xFFFDECEA) : const Color(0xFFE8F5E9),
        border: Border.all(color: _alert ? const Color(0xFFF5C2C0) : const Color(0xFFB7DFB9)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Semantics(
        liveRegion: true,
        child: spans == null
            ? Text(message!, style: TextStyle(color: fg, height: 1.5))
            : Text.rich(
                TextSpan(children: spans),
                style: TextStyle(color: fg, height: 1.5),
              ),
      ),
    );
  }
}

/// 画面下部のリンク（Angular 版の .links）
class LinkList extends StatelessWidget {
  const LinkList({super.key, required this.links});

  /// 表示する文言と押したときの処理
  final List<(String, VoidCallback)> links;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (label, onTap) in links)
            TextButton(
              onPressed: onTap,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 6),
                foregroundColor: const Color(0xFF1565C0),
                alignment: Alignment.centerLeft,
              ),
              child: Text(label, style: const TextStyle(decoration: TextDecoration.underline)),
            ),
        ],
      ),
    );
  }
}

/// 入力欄の間隔
const fieldGap = SizedBox(height: 12);

/// 入力欄の見た目
InputDecoration fieldDecoration(String label, {String? hint, String? helper}) => InputDecoration(
  labelText: label,
  hintText: hint,
  helperText: helper,
  helperMaxLines: 2,
  errorMaxLines: 3,
  border: const OutlineInputBorder(),
  filled: true,
  fillColor: Colors.white,
);

/// 主ボタン（青）。[busy] の間は押せない
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, required this.onPressed, this.busy = false});

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
        child: busy
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(label),
      ),
    );
  }
}

/// 危険な操作のボタン（赤文字）
class DangerButton extends StatelessWidget {
  const DangerButton({super.key, required this.label, required this.onPressed, this.busy = false});

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: OutlinedButton(
        onPressed: busy ? null : onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFFC62828),
          side: const BorderSide(color: Color(0xFFE0A0A0)),
          minimumSize: const Size.fromHeight(44),
        ),
        child: Text(label),
      ),
    );
  }
}

/// 確認ダイアログ（Angular 版の confirm()）。OK なら true
Future<bool> confirmDialog(
  BuildContext context,
  String message, {
  String ok = 'OK',
  String cancel = 'キャンセル',
  bool danger = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(cancel)),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: danger ? TextButton.styleFrom(foregroundColor: const Color(0xFFC62828)) : null,
          child: Text(ok),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// フォームの中のチェックボックス（入力チェック付き）
class CheckboxFormField extends FormField<bool> {
  CheckboxFormField({
    super.key,
    required String label,
    bool initialValue = false,
    super.validator,
    ValueChanged<bool>? onChanged,
  }) : super(
         initialValue: initialValue,
         builder: (state) => Column(
           crossAxisAlignment: CrossAxisAlignment.start,
           children: [
             CheckboxListTile(
               value: state.value ?? false,
               onChanged: (v) {
                 state.didChange(v ?? false);
                 onChanged?.call(v ?? false);
               },
               title: Text(label, style: const TextStyle(fontSize: 14)),
               controlAffinity: ListTileControlAffinity.leading,
               contentPadding: EdgeInsets.zero,
               dense: true,
             ),
             if (state.hasError) Text(state.errorText!, style: const TextStyle(color: Color(0xFFD33333), fontSize: 12)),
           ],
         ),
       );
}
