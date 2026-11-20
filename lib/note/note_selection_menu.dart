import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;

import '../i18n/app_language.dart';
import '../theme/app_theme.dart';
import '../util/note_meta.dart';

/// 选区菜单里出现哪些项（顺序即展示顺序）。
///
/// 选中内容里带网址时最前面是「跳转浏览器 / 复制链接」——点正文里的链接本身
/// 不跳浏览器，只有点了这一项才拉起。剩下按常规剪切/复制/粘贴/全选。
/// 抽成纯函数是为了让顺序能被单测锁住，不用去模拟长按手势。
/// 放不下时 flutter_quill 自带的溢出机制会把后面几项折成「⋮」，
/// 这里不自己拼二级菜单，避免多一套展开状态。
///
/// 默认返回中文标签；[en] 为真时返回英文标签（键位顺序完全一致）。
List<String> noteSelectionMenuLabels({
  String? url,
  required bool hasSelection,
  bool en = false,
}) => [
  if (url != null) en ? 'Open in browser' : '跳转浏览器',
  if (url != null) en ? 'Copy link' : '复制链接',
  if (hasSelection) en ? 'Cut' : '剪切',
  if (hasSelection) en ? 'Copy' : '复制',
  en ? 'Paste' : '粘贴',
  en ? 'Select all' : '全选',
];

/// 中文选区菜单。接管 flutter_quill 默认那套英文按钮，并把「跳转浏览器 /
/// 复制链接」接到自己的动作上（默认的 launch 动作会直接把链接甩给浏览器）。
Widget buildNoteContextMenu({
  required BuildContext context,
  required q.QuillRawEditorState rawState,
  required AppPalette palette,
  required void Function(String url) onOpenLink,
}) {
  final value = rawState.textEditingValue;
  final selection = value.selection;
  final hasSelection = selection.isValid && !selection.isCollapsed;
  final selectedText = hasSelection ? value.text.substring(selection.start, selection.end) : '';
  final url = hasSelection ? urlInRange(value.text, selection.start, selection.end) : null;

  Widget item(String label, VoidCallback onPressed) {
    return TextSelectionToolbarTextButton(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      onPressed: onPressed,
      child: Text(label, style: TextStyle(fontSize: 14, color: palette.textPrimary)),
    );
  }

  void copyLink() {
    rawState.hideToolbar();
    Clipboard.setData(ClipboardData(text: url!));
  }

  void cut() {
    Clipboard.setData(ClipboardData(text: selectedText));
    rawState.cutSelection(SelectionChangedCause.toolbar);
  }

  void copy() {
    rawState.hideToolbar();
    Clipboard.setData(ClipboardData(text: selectedText));
  }

  void paste() {
    rawState.hideToolbar();
    rawState.pasteText(SelectionChangedCause.toolbar);
  }

  void selectAll() => rawState.selectAll(SelectionChangedCause.toolbar);

  final labels = noteSelectionMenuLabels(
    url: url,
    hasSelection: hasSelection,
    en: LanguageStore.instance.isEnglish,
  );
  // 动作按同一顺序排，跟标签一一对应，不靠文本比对
  final actions = <VoidCallback>[
    if (url != null) () {
      rawState.hideToolbar();
      onOpenLink(url);
    },
    if (url != null) copyLink,
    if (hasSelection) cut,
    if (hasSelection) copy,
    paste,
    selectAll,
  ];
  final children = <Widget>[
    for (var i = 0; i < labels.length; i++) item(labels[i], actions[i]),
  ];

  return AdaptiveTextSelectionToolbar(anchors: rawState.contextMenuAnchors, children: children);
}
