import 'package:flutter/material.dart';

import '../i18n/app_language.dart';
import '../theme/app_theme.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 命名输入框：打开即全选，确定回传文本。
///
/// 注意：输入框控制器由对话框自身持有并在其 `dispose` 里释放。
/// 若在 `showDialog` 返回后立刻 dispose，对话框此时仍在退场动画中、
/// TextField 还在监听 controller，会抛
/// 「A TextEditingController was used after being disposed」并连带
/// 触发 `InheritedElement.debugDeactivated` 的断言红屏。
Future<String?> askNameDialog(
  BuildContext context, {
  required String title,
  String initial = '',
  String? hint,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _NameInputDialog(
      title: title,
      initial: initial,
      hint: hint ?? _s('给一个名字', 'Enter a name'),
    ),
  );
}

class _NameInputDialog extends StatefulWidget {
  const _NameInputDialog({required this.title, required this.initial, required this.hint});

  final String title;
  final String initial;
  final String hint;

  @override
  State<_NameInputDialog> createState() => _NameInputDialogState();
}

class _NameInputDialogState extends State<_NameInputDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.initial.length);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);

    return AlertDialog(
      backgroundColor: palette.sheetBg,
      titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
      contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      title: Text(widget.title, style: dialogTitleStyle(palette)),
      content: TextField(
        controller: _controller,
        autofocus: true,
        style: TextStyle(fontSize: 16, color: palette.textPrimary),
        cursorColor: palette.brandBlue,
        decoration: InputDecoration(
          hintText: widget.hint,
          hintStyle: TextStyle(fontSize: 16, color: palette.textTertiary),
          focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: palette.brandBlue)),
          enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: palette.cardStroke)),
        ),
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: [
        TextButton(
          style: dialogActionStyle(palette, color: palette.textSecondary),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(_s('取消', 'Cancel')),
        ),
        TextButton(
          style: dialogActionStyle(palette),
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(_s('确定', 'OK')),
        ),
      ],
    );
  }
}
