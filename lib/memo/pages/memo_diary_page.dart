import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/note_doc.dart';
import '../../note/note_editor.dart';
import '../../note/note_editor_controller.dart';
import '../../note/note_toolbar.dart';
import '../../pages/note_share_preview_page.dart';
import '../../services/image_service.dart';
import '../../services/share_service.dart';
import '../../theme/app_theme.dart';
import '../data/memo_store.dart';
import '../engine/memo_engine.dart';
import '../models/memo_models.dart';
import '../widgets/memo_widgets.dart';

/// 日记：独立编辑页，可选标题，一天可以写多篇
///
/// 正文用的是认知树文件那套编辑器（[NoteEditorController] + [NoteEditor] +
/// [NoteToolbar]）：插入图片、标题层级、加粗/斜体/下划线/删除线/颜色、
/// 对齐、有序无序列表、缩进、引用、撤销重做、分享，一样不差。
/// 存盘格式也跟着用 `#xunji:doc:2:` 块 JSON，和老纯文本的日记共用 `text` 字段，
/// 读的时候 [NoteDoc.fromContent] 两种都能解析，老日记不用迁移。
///
/// 正文一样是边写边存（防抖 600ms），标题留空就用正文首行当标题；
/// 正文与标题都为空时退出不落记录。
class MemoDiaryPage extends StatefulWidget {
  const MemoDiaryPage({super.key, this.initial});

  final MemoItem? initial;

  @override
  State<MemoDiaryPage> createState() => _MemoDiaryPageState();
}

enum _ImageSource { gallery, camera }

class _MemoDiaryPageState extends State<MemoDiaryPage> {
  /// 停手多久之后自动落盘
  static const Duration _saveDelay = Duration(milliseconds: 600);

  final TextEditingController _title = TextEditingController();
  final ScrollController _scroll = ScrollController();

  late final NoteDoc _doc;
  late final NoteEditorController _editor;

  Timer? _debounce;
  bool _dirty = false;
  bool _stylesOpen = false;
  bool _colorsOpen = false;

  String? _id;
  DateTime? _createdAt;
  DateTime? _updatedAt;

  @override
  void initState() {
    super.initState();
    _id = widget.initial?.id;
    _createdAt = widget.initial?.createdAt;
    _updatedAt = widget.initial?.updatedAt;
    _title.text = widget.initial?.title ?? '';
    // 老日记是纯文本，fromContent 会按换行拆成普通段落；新日记带块 JSON 前缀
    _doc = NoteDoc.fromContent(widget.initial?.text ?? '');
    _editor = NoteEditorController(doc: _doc)..onChanged = _onBodyChanged;
    _title.addListener(_onTitleChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // 打开就是来写正文的：光标直接落在文末，键盘一起弹起来
      if (_doc.isEmpty && _title.text.trim().isEmpty) {
        _editor.focusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _title.removeListener(_onTitleChanged);
    _title.dispose();
    _scroll.dispose();
    _editor.dispose();
    super.dispose();
  }

  bool get _blank => _title.text.trim().isEmpty && _doc.isEmpty;

  void _onTitleChanged() => _markEdited();

  void _onBodyChanged() => _markEdited();

  void _markEdited() {
    if (!mounted) return;
    setState(() {
      _dirty = true;
      _updatedAt = DateTime.now();
    });
    _debounce?.cancel();
    _debounce = Timer(_saveDelay, _flush);
  }

  Future<void> _flush() async {
    if (_blank) {
      if (mounted && _dirty) setState(() => _dirty = false);
      return;
    }
    _editor.syncFromControllers();
    final DateTime now = DateTime.now();
    final String id = _id ?? MemoEngine.newId();
    final DateTime created = _createdAt ?? now;
    final MemoItem item = MemoItem(
      id: id,
      kind: MemoKind.diary,
      title: _title.text.trim(),
      text: _doc.toContent(),
      createdAt: created,
      updatedAt: _updatedAt ?? now,
    );
    _id = id;
    _createdAt = created;
    await MemoStore.instance.upsert(item, touch: false);
    if (mounted) setState(() => _dirty = false);
  }

  Future<void> _close() async {
    _debounce?.cancel();
    if (_blank) {
      final String? id = _id;
      if (id != null) await MemoStore.instance.moveToTrash(id);
    } else {
      await _flush();
    }
    if (mounted) Navigator.of(context).pop();
  }

  // ---- 图片 ----

  Future<String?> _requestImage() async {
    final AppPalette palette = paletteOf(context);
    final _ImageSource? source = await showModalBottomSheet<_ImageSource>(
      context: context,
      backgroundColor: palette.sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) {
        final AppPalette sheetPalette = paletteOf(sheetContext);
        Widget row(String label, IconData icon, _ImageSource value) {
          return InkWell(
            onTap: () => Navigator.of(sheetContext).pop(value),
            child: SizedBox(
              height: 56,
              child: Row(
                children: <Widget>[
                  const SizedBox(width: 20),
                  Icon(icon, size: 20, color: sheetPalette.textPrimary),
                  const SizedBox(width: 14),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      color: sheetPalette.textPrimary,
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
            children: <Widget>[
              row('从相册选择', Icons.photo_library_outlined, _ImageSource.gallery),
              row('拍照', Icons.photo_camera_outlined, _ImageSource.camera),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (source == null || !mounted) return null;
    try {
      return source == _ImageSource.gallery
          ? await ImageService.pickFromGallery()
          : await ImageService.takePhoto();
    } on PlatformException catch (error) {
      if (mounted) _snack(error.message ?? '打不开相机或相册');
      return null;
    }
  }

  Future<void> _insertImage() async {
    final String? path = await _requestImage();
    if (path == null || path.isEmpty || !mounted) return;
    // 编辑器没聚焦时光标停在文档开头，图会插到全文最前面。
    // 先落到文末再插，符合「写到哪、图就跟到哪」的直觉。
    if (!_editor.focusNode.hasFocus) _editor.focusAtEnd();
    _editor.insertImage(path);
  }

  // ---- 分享 ----

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 1600),
        ),
      );
  }

  Future<void> _openShareSheet() async {
    final AppPalette palette = paletteOf(context);
    final String? picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: palette.sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) {
        Widget row(String label, String subtitle, String value) {
          return InkWell(
            onTap: () => Navigator.of(sheetContext).pop(value),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: TextStyle(fontSize: 16, color: palette.textPrimary),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: palette.textTertiary),
                  ),
                ],
              ),
            ),
          );
        }

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 18, bottom: 6),
                child: Text(
                  '分享日记',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              row('以文字形式分享', '只发标题和正文文字，正文里的图片不跟着走', 'text'),
              row('以图片形式分享', '把整篇渲染成一张长图，文字和图片一起发出去', 'image'),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: TextButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    style: TextButton.styleFrom(
                      backgroundColor: palette.surfaceContainer,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                      ),
                    ),
                    child: Text(
                      '取消',
                      style: TextStyle(
                        fontSize: 15,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
    if (!mounted || picked == null) return;
    _editor.syncFromControllers();
    if (!mounted) return;
    if (picked == 'text') {
      await _shareAsText();
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => NoteSharePreviewPage(
            title: _title.text.trim().isEmpty ? '未命名' : _title.text.trim(),
            updatedAt: (_updatedAt ?? DateTime.now()).millisecondsSinceEpoch,
            doc: _doc,
          ),
        ),
      );
    }
  }

  Future<void> _shareAsText() async {
    final String plain = _doc.toPlainText().trim();
    final String firstLine = plain.isEmpty
        ? ''
        : plain.split('\n').first.trim();
    final String title = _title.text.trim().isEmpty
        ? (firstLine.isEmpty ? '未命名' : firstLine)
        : _title.text.trim();
    final String text = plain.isEmpty ? title : '$title\n\n$plain';
    final bool ok = await ShareService.shareText(title: title, text: text);
    if (!mounted) return;
    if (!ok) _snack('当前设备没有可用的分享面板');
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final bool keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    // 元信息行固定用创建时间：编辑时不会跟着打字跳，和「这篇是什么时候写的」对得上
    final DateTime stamp = _createdAt ?? DateTime.now();
    final int chars = _doc.charCount();
    final TextStyle metaStyle = TextStyle(
      fontSize: 12,
      height: 1.4,
      color: palette.textTertiary,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) _close();
      },
      child: Scaffold(
        backgroundColor: palette.surface,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              MemoTopBar(
                title: '日记',
                onBack: _close,
                actions: <Widget>[
                  Center(
                    child: Text(
                      _dirty ? '正在保存…' : '已自动保存',
                      style: TextStyle(
                        fontSize: 11,
                        color: _dirty
                            ? palette.textSecondary
                            : palette.textTertiary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _openShareSheet,
                    tooltip: '分享',
                    icon: Icon(
                      Icons.share_outlined,
                      size: 22,
                      color: palette.textPrimary,
                    ),
                    constraints: const BoxConstraints.tightFor(
                      width: 44,
                      height: 44,
                    ),
                    padding: EdgeInsets.zero,
                  ),
                  const SizedBox(width: 4),
                ],
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      controller: _scroll,
                      // 正文不满一屏时也要能上下拖：滚一下才有「这一页还在」的手感
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Stack(
                          fit: StackFit.passthrough,
                          children: <Widget>[
                            // 正文外的空白也能点进编辑：垫一层接收点按的底，
                            // 按点到的位置落光标（点在最后一行下面就是文末）
                            Positioned.fill(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTapDown: (details) =>
                                    _editor.focusAt(details.globalPosition),
                              ),
                            ),
                            Padding(
                              // 22 的左右内边距配 26 号大标题：标题、时间、正文三条线都从这一条左边缘起
                              padding: const EdgeInsets.fromLTRB(
                                22,
                                22,
                                22,
                                40,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  TextField(
                                    key: const ValueKey<String>(
                                      'memo_diary_title',
                                    ),
                                    controller: _title,
                                    cursorColor: palette.brandBlue,
                                    textInputAction: TextInputAction.next,
                                    // 标题敲完回车直接进正文，少一次点击
                                    onSubmitted: (_) => _editor.focusAtEnd(),
                                    style: TextStyle(
                                      fontSize: 28,
                                      height: 1.2,
                                      fontWeight: FontWeight.w700,
                                      color: palette.textPrimary,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: '标题',
                                      hintStyle: TextStyle(
                                        fontSize: 28,
                                        height: 1.2,
                                        fontWeight: FontWeight.w700,
                                        color: palette.textTertiary.withValues(
                                          alpha: 0.6,
                                        ),
                                      ),
                                      border: InputBorder.none,
                                      isCollapsed: true,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(top: 3),
                                    child: Row(
                                      children: <Widget>[
                                        Text(
                                          MemoEngine.diaryStampText(stamp),
                                          style: metaStyle,
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                          ),
                                          child: Text(
                                            '|',
                                            style: metaStyle.copyWith(
                                              color: palette.textTertiary
                                                  .withValues(alpha: 0.45),
                                            ),
                                          ),
                                        ),
                                        Text('$chars字', style: metaStyle),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  NoteEditor(
                                    controller: _editor,
                                    scrollController: _scroll,
                                    onRequestImage: _requestImage,
                                    contentPadding: 22,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (keyboardOpen)
                NoteToolbar(
                  palette: palette,
                  controller: _editor,
                  onInsertImage: _insertImage,
                  stylesOpen: _stylesOpen,
                  onToggleStyles: () =>
                      setState(() => _stylesOpen = !_stylesOpen),
                  colorOpen: _colorsOpen,
                  onToggleColors: () =>
                      setState(() => _colorsOpen = !_colorsOpen),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
