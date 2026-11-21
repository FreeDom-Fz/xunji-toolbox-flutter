import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/note_doc.dart';
import '../data/tree_models.dart';
import '../data/tree_repository.dart';
import '../i18n/app_language.dart';
import '../note/note_editor.dart';
import '../note/note_editor_controller.dart';
import '../note/note_toolbar.dart';
import '../services/image_service.dart';
import '../services/share_service.dart';
import '../theme/app_theme.dart';
import '../util/note_meta.dart';
import '../widgets/app_toast.dart';
import 'note_share_preview_page.dart';

/// 便签详情：置顶栏 → 所属文件夹 chip → 标题 → 上次编辑时间 / 字数 → 正文。
/// 进页面时列表已经往上顶了一段，chip 正好藏在置顶栏后面；手指往下拖才露出来，
/// 往上滑又缩回去。
///
/// 编辑区域由三部分组成：
/// - [NoteEditorController]：文档、光标、所有编辑动作；
/// - [NoteEditor]：Quill 本体 + 图片/链接的界面动作；
/// - [NoteToolbar]：键盘上方的格式条。
/// 这一页只负责「可点、可存、可分享」。
class FileDetailPage extends StatefulWidget {
  const FileDetailPage({super.key, required this.treeId, required this.nodeId});

  final String treeId;
  final String nodeId;

  @override
  State<FileDetailPage> createState() => _FileDetailPageState();
}

enum _ImageSource { gallery, camera }

class _FileDetailPageState extends State<FileDetailPage> with WidgetsBindingObserver {
  /// chip 连同它的上下留白一共占的高度，也是进页面时的初始滚动量
  static const double _chipBlock = 54;

  /// 停手多久之后自动落盘
  static const Duration _autosaveDelay = Duration(milliseconds: 800);

  final TreeRepository _repo = TreeRepository.instance;
  final TextEditingController _title = TextEditingController();
  final ScrollController _scroll = ScrollController(initialScrollOffset: _chipBlock);

  late final NoteEditorController _editor;
  late NoteDoc _doc;

  bool _deleted = false;
  bool _snapping = false;
  bool _stylesOpen = false;
  bool _colorsOpen = false;
  int _updatedAt = 0;
  String _folderLabel = '';

  Timer? _autosave;
  bool _saving = false;
  bool _saveAgain = false;

  bool get _en => LanguageStore.instance.isEnglish;

  String _s(String zh, String en) => _en ? en : zh;

  /// 便签挂在根层时 chip 显示内置树名；英文界面只换显示，不动已存数据
  String get _folderLabelShown => _en && _folderLabel == '认知树' ? 'Cognition tree' : _folderLabel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final node = TreeNode.find(_repo.roots(widget.treeId), widget.nodeId);
    _doc = NoteDoc.fromContent(node?.content ?? '');
    _editor = NoteEditorController(doc: _doc)..onChanged = _onDocChanged;
    if (node != null) {
      _title.text = node.title;
      _updatedAt = node.updatedAt;
    }
    _folderLabel = _repo.folderLabelOf(widget.treeId, widget.nodeId);
    _title.addListener(_onTitleEdited);
    _scroll.addListener(_onScroll);
  }

  void _onTitleEdited() {
    if (!mounted) {
      return;
    }
    setState(() => _updatedAt = DateTime.now().millisecondsSinceEpoch);
    _scheduleSave();
  }

  void _onDocChanged() {
    if (!mounted) {
      return;
    }
    setState(() => _updatedAt = DateTime.now().millisecondsSinceEpoch);
    _scheduleSave();
  }

  void _onScroll() {
    // 只在松手吸附那段用；置顶栏没有细线，滚动本身不需要重绘
  }

  /// 松手后如果正停在「chip 露出一半」的位置，就往最近的一头收一下：
  /// 露得多就全露（offset 0），露得少就再塞回置顶栏后面（offset = chip 高度）
  void _snapChip() {
    if (!_scroll.hasClients || _snapping) {
      return;
    }
    final offset = _scroll.offset;
    if (offset <= 0.5 || offset >= _chipBlock - 0.5) {
      return;
    }
    final target = offset < _chipBlock / 2 ? 0.0 : _chipBlock;
    _snapping = true;
    _scroll
        .animateTo(target, duration: const Duration(milliseconds: 180), curve: Curves.easeOutCubic)
        .whenComplete(() => _snapping = false);
  }

  void _scheduleSave() {
    _autosave?.cancel();
    _autosave = Timer(_autosaveDelay, _save);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    // 退到后台就落盘，等价于原生版的 onPause 自动保存
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _save();
    }
  }

  @override
  void dispose() {
    _autosave?.cancel();
    _save();
    WidgetsBinding.instance.removeObserver(this);
    _title.dispose();
    _scroll.dispose();
    _editor.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_deleted) {
      return;
    }
    // 同一时间只跑一次落盘；期间又有改动就再补一次，避免两次写互相覆盖
    if (_saving) {
      _saveAgain = true;
      return;
    }
    _saving = true;
    try {
      do {
        _saveAgain = false;
        _editor.syncFromControllers();
        final title = _title.text.trim();
        await _repo.updateFile(
          widget.treeId,
          widget.nodeId,
          title.isEmpty ? TreeNode.untitled : title,
          _doc.toContent(),
        );
      } while (_saveAgain);
    } finally {
      _saving = false;
    }
  }

  Future<String?> _requestImage() async {
    final source = await showModalBottomSheet<_ImageSource>(
      context: context,
      backgroundColor: paletteOf(context).sheetBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (sheetContext) {
        final palette = paletteOf(sheetContext);
        Widget row(String label, IconData icon, _ImageSource value) {
          return InkWell(
            onTap: () => Navigator.of(sheetContext).pop(value),
            child: SizedBox(
              height: 56,
              child: Row(
                children: [
                  const SizedBox(width: 20),
                  Icon(icon, size: 20, color: palette.textPrimary),
                  const SizedBox(width: 14),
                  Text(label, style: TextStyle(fontSize: 15, color: palette.textPrimary)),
                ],
              ),
            ),
          );
        }

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              row(_s('从相册选择', 'Choose from library'), Icons.photo_library_outlined, _ImageSource.gallery),
              row(_s('拍照', 'Take a photo'), Icons.photo_camera_outlined, _ImageSource.camera),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (source == null || !mounted) {
      return null;
    }
    try {
      return source == _ImageSource.gallery ? await ImageService.pickFromGallery() : await ImageService.takePhoto();
    } on PlatformException catch (error) {
      if (mounted) {
        _snack(error.message ?? _s('打不开相机或相册', 'Cannot open the camera or photo library'));
      }
      return null;
    }
  }

  Future<void> _insertImage() async {
    final path = await _requestImage();
    if (path == null || path.isEmpty || !mounted) {
      return;
    }
    _editor.insertImage(path);
  }

  Future<void> _openShareSheet(AppPalette palette) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: palette.sheetBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (sheetContext) {
        Widget row(String label, String subtitle, String value) {
          return InkWell(
            onTap: () => Navigator.of(sheetContext).pop(value),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 16, color: palette.textPrimary)),
                  const SizedBox(height: 3),
                  Text(subtitle, style: TextStyle(fontSize: 12, color: palette.textTertiary)),
                ],
              ),
            ),
          );
        }

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 18, bottom: 6),
                child: Text(
                  _s('分享笔记', 'Share note'),
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: palette.textPrimary),
                ),
              ),
              row(
                _s('以文字形式分享', 'Share as text'),
                _s('只发标题和正文文字，正文里的图片不跟着走', 'Sends only the title and text; images in the body are left out'),
                'text',
              ),
              row(
                _s('以图片形式分享', 'Share as image'),
                _s('把整篇渲染成一张长图，文字和图片一起发出去', 'Renders the whole note as one long image with text and pictures'),
                'image',
              ),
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
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                    ),
                    child: Text(_s('取消', 'Cancel'), style: TextStyle(fontSize: 15, color: palette.textPrimary)),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
    if (!mounted || picked == null) {
      return;
    }
    _editor.syncFromControllers();
    if (!mounted) {
      return;
    }
    if (picked == 'text') {
      await _shareAsText();
    } else if (picked == 'image') {
      await _openImagePreview();
    }
  }

  Future<void> _shareAsText() async {
    final title = _title.text.trim().isEmpty ? TreeNode.untitled : _title.text.trim();
    final body = _doc.toPlainText().trim();
    final text = body.isEmpty ? title : '$title\n\n$body';
    final ok = await ShareService.shareText(title: title, text: text);
    if (!mounted) {
      return;
    }
    if (!ok) {
      _snack(_s('当前设备没有可用的分享面板', 'No share sheet is available on this device'));
    }
  }

  Future<void> _openImagePreview() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NoteSharePreviewPage(title: _title.text, updatedAt: _updatedAt, doc: _doc),
      ),
    );
  }

  void _snack(String message) {
    AppToast.show(context,
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 1600),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final chars = _doc.charCount();
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          _save();
        }
      },
      child: Scaffold(
        backgroundColor: palette.surface,
        body: SafeArea(
          child: Column(
            children: [
              _buildTopBar(palette),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // 内容至少和视口一样高，再加 chip 那一段，这样即使便签只有一行，
                    // 也能往上顶出 chip 的高度，让 chip 进得去置顶栏后面
                    return NotificationListener<ScrollEndNotification>(
                      onNotification: (notification) {
                        _snapChip();
                        return false;
                      },
                      child: Scrollbar(
                        controller: _scroll,
                        thickness: 2,
                        radius: const Radius.circular(1),
                        interactive: false,
                        child: SingleChildScrollView(
                          controller: _scroll,
                          physics: const AlwaysScrollableScrollPhysics(),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minHeight: constraints.maxHeight + _chipBlock),
                            child: Stack(
                              fit: StackFit.passthrough,
                              children: [
                                // 正文以外的空白也能点进编辑：垫一层接收点按的底，
                                // 按点到的位置落光标（点最后一行下面就是文末）
                                Positioned.fill(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTapDown: (details) => _editor.focusAt(details.globalPosition),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 40),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      SizedBox(
                                        height: _chipBlock,
                                        child: Padding(
                                          padding: const EdgeInsets.only(top: 10),
                                          child: Align(
                                            alignment: Alignment.centerLeft,
                                            child: _buildFolderChip(palette),
                                          ),
                                        ),
                                      ),
                                      TextField(
                                        controller: _title,
                                        cursorColor: palette.brandBlue,
                                        textInputAction: TextInputAction.next,
                                        // 标题敲完回车直接进正文，少一次点击
                                        onSubmitted: (_) => _editor.focusAtEnd(),
                                        style: TextStyle(
                                          fontSize: 19,
                                          fontWeight: FontWeight.w700,
                                          color: palette.textPrimary,
                                        ),
                                        decoration: InputDecoration(
                                          isDense: true,
                                          border: InputBorder.none,
                                          hintText: _s('标题', 'Title'),
                                          hintStyle: TextStyle(
                                            fontSize: 19,
                                            fontWeight: FontWeight.w700,
                                            color: palette.textTertiary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _en
                                            ? 'Last edited ${formatNoteTimeEn(_updatedAt)} | $chars characters'
                                            : '上次编辑 ${formatNoteTime(_updatedAt)} ｜ $chars字',
                                        style: TextStyle(fontSize: 12, color: palette.textTertiary),
                                      ),
                                      const SizedBox(height: 10),
                                      NoteEditor(
                                        controller: _editor,
                                        scrollController: _scroll,
                                        onRequestImage: _requestImage,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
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
                  onToggleStyles: () => setState(() => _stylesOpen = !_stylesOpen),
                  colorOpen: _colorsOpen,
                  onToggleColors: () => setState(() => _colorsOpen = !_colorsOpen),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(AppPalette palette) {
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: _s('返回上一级', 'Back'),
            icon: Icon(Icons.arrow_back, size: 22, color: palette.textPrimary),
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            padding: EdgeInsets.zero,
          ),
          const Spacer(),
          IconButton(
            onPressed: () => _openShareSheet(palette),
            tooltip: _s('分享', 'Share'),
            icon: Icon(Icons.share_outlined, size: 22, color: palette.textPrimary),
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            padding: EdgeInsets.zero,
          ),
          IconButton(
            onPressed: () => _confirmDelete(palette),
            tooltip: _s('删除', 'Delete'),
            icon: Icon(Icons.delete_outline, size: 22, color: palette.danger),
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            padding: EdgeInsets.zero,
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  Widget _buildFolderChip(AppPalette palette) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(color: palette.iconTileBg, borderRadius: BorderRadius.circular(16)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.folder_outlined, size: 14, color: palette.brandBlueDark),
            const SizedBox(width: 6),
            Text(
              _folderLabelShown,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: palette.brandBlueDark),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(AppPalette palette) async {
    final node = TreeNode.find(_repo.roots(widget.treeId), widget.nodeId);
    final title = (node?.title ?? '').trim();

    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: palette.sheetBg,
            titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
            contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            title: Text(_s('删除便签', 'Delete note'), style: dialogTitleStyle(palette)),
            content: Text(
              _en
                  ? '"${title.isEmpty ? TreeNode.untitled : title}" will be deleted. This cannot be undone.'
                  : '「${title.isEmpty ? TreeNode.untitled : title}」删除后无法恢复。',
              style: dialogBodyStyle(palette),
            ),
            actions: [
              TextButton(
                style: dialogActionStyle(palette, color: palette.textSecondary),
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(_s('取消', 'Cancel')),
              ),
              TextButton(
                style: dialogActionStyle(palette, color: palette.danger),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(_s('删除', 'Delete')),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) {
      return;
    }
    _deleted = true;
    await _repo.deleteNode(widget.treeId, widget.nodeId);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }
}
