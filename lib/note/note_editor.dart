import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as q;

import '../i18n/app_language.dart';
import '../services/link_service.dart';
import '../theme/app_theme.dart';
import 'note_editor_controller.dart';
import 'note_image_embed.dart';
import 'note_selection_menu.dart';
import 'note_styles.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 便签正文：整篇一个富文本编辑器（flutter_quill）。
///
/// 选区天然跨段，选中多段后点工具条的样式按钮就是一次性批量改样式；
/// 存盘格式仍是 `#xunji:doc:2:` 块 JSON，靠数据层的桥来回转换。
///
/// 这个 widget 只管「把 Quill 组装起来 + 图片/链接的界面动作」，
/// 编辑逻辑和状态都在 [NoteEditorController] 里，页面不需要 GlobalKey 去反查。
class NoteEditor extends StatefulWidget {
  const NoteEditor({
    super.key,
    required this.controller,
    required this.onRequestImage,
    this.scrollController,
    this.contentPadding = 18,
  });

  final NoteEditorController controller;

  /// 让上层弹「相册 / 拍照」，返回图片绝对路径；取消返回 null
  final Future<String?> Function() onRequestImage;

  /// 页面本身的滚动控制器。交给 Quill 后，它会把光标滚进可视区
  /// （包括键盘弹起后可视区变矮的情况）。
  final ScrollController? scrollController;

  /// 页面正文区的左右内边距。插入图片按它算宽度，图才能和文字左右对齐。
  final double contentPadding;

  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> {
  final GlobalKey<q.EditorState> _editorKey = GlobalKey<q.EditorState>();

  /// Quill 的 scrollController 参数不允许为空；没传页面滚动器时用这个空转的兜底，
  /// 它永远不会挂上视图，所以只是让 quill 不去做「滚到光标」这件事。
  final ScrollController _fallbackScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    widget.controller.editorKey = _editorKey;
  }

  @override
  void dispose() {
    if (widget.controller.editorKey == _editorKey) {
      widget.controller.editorKey = null;
    }
    _fallbackScroll.dispose();
    super.dispose();
  }

  AppPalette get _palette => paletteOf(context);

  void _openLink(String url) {
    widget.controller.focusNode.unfocus();
    LinkService.openUrl(url);
  }

  void _showImageViewer(String path) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4,
                child: Center(
                  child: Image.file(File(path), fit: BoxFit.contain),
                ),
              ),
            ),
            Positioned(
              left: 8,
              top: 8,
              child: IconButton(
                tooltip: _s('关闭', 'Close'),
                onPressed: () => Navigator.of(dialogContext).pop(),
                icon: const Icon(Icons.close, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _replaceImage(String path) async {
    final next = await widget.onRequestImage();
    if (next == null || next.isEmpty) {
      return;
    }
    widget.controller.replaceImage(path, next);
  }

  void _showImageActions(String path) {
    final palette = _palette;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) {
        Widget row(
          String label,
          IconData icon,
          VoidCallback onTap, {
          bool danger = false,
        }) {
          return InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 56,
              child: Row(
                children: [
                  const SizedBox(width: 20),
                  Icon(
                    icon,
                    size: 20,
                    color: danger ? palette.danger : palette.textPrimary,
                  ),
                  const SizedBox(width: 14),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      color: danger ? palette.danger : palette.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              row(_s('查看大图', 'View full size'), Icons.fullscreen, () {
                Navigator.of(sheetContext).pop();
                _showImageViewer(path);
              }),
              row(_s('替换图片', 'Replace image'), Icons.swap_horiz, () {
                Navigator.of(sheetContext).pop();
                _replaceImage(path);
              }),
              row(_s('删除图片', 'Delete image'), Icons.delete_outline, () {
                Navigator.of(sheetContext).pop();
                widget.controller.deleteImage(path);
              }, danger: true),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  /// 长按链接时的动作层（接管 flutter_quill 默认的英文底部弹层）。
  /// 返回 launch 会走 onLaunchUrl（那是空实现），所以这里统一返回 none，
  /// 真要跳浏览器是自己调 LinkService。
  Future<q.LinkMenuAction> _pickLinkAction(
    BuildContext context,
    String link,
    q.Node node,
  ) async {
    final palette = paletteOf(context);
    final result = await showModalBottomSheet<q.LinkMenuAction>(
      context: context,
      backgroundColor: palette.sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) {
        Widget row(String label, IconData icon, VoidCallback onTap) {
          return InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 56,
              child: Row(
                children: [
                  const SizedBox(width: 20),
                  Icon(icon, size: 20, color: palette.textPrimary),
                  const SizedBox(width: 14),
                  Text(
                    label,
                    style: TextStyle(fontSize: 15, color: palette.textPrimary),
                  ),
                ],
              ),
            ),
          );
        }

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
                child: Text(
                  link,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: palette.textTertiary),
                ),
              ),
              row(_s('跳转浏览器', 'Open in browser'), Icons.open_in_browser, () {
                Navigator.of(sheetContext).pop(q.LinkMenuAction.none);
                _openLink(link);
              }),
              row(_s('复制链接', 'Copy link'), Icons.link, () {
                Navigator.of(sheetContext).pop(q.LinkMenuAction.copy);
              }),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    return result ?? q.LinkMenuAction.none;
  }

  @override
  Widget build(BuildContext context) {
    final palette = _palette;
    final width =
        MediaQuery.sizeOf(context).width - widget.contentPadding * 2 - 4;

    return q.QuillEditor(
      controller: widget.controller.controller,
      focusNode: widget.controller.focusNode,
      scrollController: widget.scrollController ?? _fallbackScroll,
      config: q.QuillEditorConfig(
        // 页面滚动交给外面那层，这里不自己滚：滚动控制器传的是页面的那个，
        // quill 靠它把光标滚进可视区（键盘弹起来也一样）
        editorKey: _editorKey,
        placeholder: _s('在这里写内容…', 'Write something…'),
        padding: EdgeInsets.zero,
        scrollable: false,
        expands: false,
        autoFocus: false,
        customStyles: noteDefaultStyles(palette),
        embedBuilders: [
          NoteImageEmbedBuilder(
            width: width,
            palette: palette,
            onTap: _showImageViewer,
            onLongPress: _showImageActions,
          ),
        ],
        contextMenuBuilder: (menuContext, rawState) => buildNoteContextMenu(
          context: menuContext,
          rawState: rawState,
          palette: paletteOf(menuContext),
          onOpenLink: _openLink,
        ),
        // 列表符号自己画：默认的「•」是字体字形，贴行盒上沿、离正文还远。
        // textScaler 传进去，系统字体调大时符号和正文也一起放大、一起对基线
        // ignore: experimental_member_use
        customLeadingBlockBuilder: (node, config) => buildNoteListLeading(
          node,
          config,
          palette,
          textScaler: MediaQuery.textScalerOf(context),
        ),
        // 链接不自动跳浏览器：只有选区菜单的「跳转浏览器」或长按链接的动作层才跳
        onLaunchUrl: (url) {},
        linkActionPickerDelegate: _pickLinkAction,
        textSelectionThemeData: TextSelectionThemeData(
          cursorColor: palette.brandBlue,
          selectionColor: palette.brandBlue.withValues(alpha: 0.25),
        ),
        enableInteractiveSelection: true,
      ),
    );
  }
}
