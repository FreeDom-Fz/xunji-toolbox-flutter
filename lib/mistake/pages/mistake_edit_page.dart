import 'dart:io';

import 'package:flutter/material.dart';

import '../../i18n/app_language.dart';
import '../../services/image_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/module_ui.dart';
import '../../widgets/simple_sheet.dart';
import '../data/mistake_store.dart';
import '../engine/mistake_engine.dart';
import '../models/mistake_models.dart';
import '../services/mistake_native.dart';
import '../services/mistake_reminder.dart';
import '../widgets/mistake_image.dart';
import 'mistake_crop_page.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 录入 / 编辑一道错题
///
/// 题干可以有图也可以纯文字；答案同理。两张图都走「选图 → 裁剪 → 原生压缩」，
/// 落盘只存文件名，换手机恢复备份时仍然找得到。
class MistakeEditPage extends StatefulWidget {
  const MistakeEditPage({super.key, this.item});

  /// 空 = 新建；非空 = 编辑
  final MistakeItem? item;

  @override
  State<MistakeEditPage> createState() => _MistakeEditPageState();
}

class _MistakeEditPageState extends State<MistakeEditPage> {
  late final TextEditingController _title;
  late final TextEditingController _subject;
  late final TextEditingController _chapter;
  late final TextEditingController _tags;
  late final TextEditingController _question;
  late final TextEditingController _answerText;
  late final TextEditingController _note;

  late MistakeCause _cause;
  late String _promptImage;
  late String _answerImage;
  late final String _stem;
  bool _busy = false;

  bool get _isNew => widget.item == null;

  @override
  void initState() {
    super.initState();
    final MistakeItem? item = widget.item;
    _title = TextEditingController(text: item?.title ?? '');
    _subject = TextEditingController(text: MistakeEngine.subjectLabel(item?.subject ?? ''));
    _chapter = TextEditingController(text: item?.chapter ?? '');
    _tags = TextEditingController(text: item == null ? '' : item.tags.join('、'));
    _question = TextEditingController(text: item?.question ?? '');
    _answerText = TextEditingController(text: item?.answerText ?? '');
    _note = TextEditingController(text: item?.note ?? '');
    _cause = item?.cause ?? MistakeCause.unknown;
    _promptImage = item?.promptImage ?? '';
    _answerImage = item?.answerImage ?? '';
    _stem = item?.id ?? 'n${DateTime.now().microsecondsSinceEpoch}';
  }

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _title,
      _subject,
      _chapter,
      _tags,
      _question,
      _answerText,
      _note,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> _subjects() {
    final List<String> list = <String>[...MistakeEngine.defaultSubjects(), ...MistakeStore.instance.subjects];
    return list.toSet().toList();
  }

  /// 英文界面下科目显示英文名，写库仍用中文原名；用户自己敲的名字原样保存
  String _subjectToStore(String shown) {
    if (!_en || shown.isEmpty) return shown;
    for (final String zh in _subjects()) {
      if (shown == MistakeEngine.subjectLabel(zh)) return zh;
    }
    return shown;
  }

  Future<void> _pickImage(String role) async {
    final String? source = await showAppSheet<String>(
      context,
      title: role == 'q' ? _s('题干图', 'Question image') : _s('答案图', 'Answer image'),
      children: <Widget>[
        SheetRow(title: _s('拍一张', 'Take a photo'), subtitle: _s('调用系统相机，拍完直接进裁剪', 'Opens the camera, then goes straight to cropping'), onTap: () => Navigator.of(context).pop('camera')),
        const SheetGap(),
        SheetRow(title: _s('从相册选', 'Pick from gallery'), subtitle: _s('试卷截图、错题 App 的截图都行', 'Paper scans and app screenshots both work'), onTap: () => Navigator.of(context).pop('gallery')),
        const SheetGap(),
        SheetRow(title: _s('粘贴剪贴板里的图', 'Paste from clipboard'), subtitle: _s('截屏后复制，再点这里', 'Copy a screenshot, then tap here'), onTap: () => Navigator.of(context).pop('paste')),
      ],
    );
    if (!mounted || source == null) return;

    String? raw;
    if (source == 'camera') {
      raw = await ImageService.takePhoto();
    } else if (source == 'gallery') {
      raw = await ImageService.pickFromGallery();
    } else {
      raw = await MistakeNative.readClipboardImage();
      if (raw == null && mounted) {
        AppToast.show(context, SnackBar(content: Text(_s('剪贴板里没有图片', 'No image in the clipboard'))));
      }
    }
    if (!mounted || raw == null) return;

    final String? name = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        settings: const RouteSettings(name: '/mistake/crop'),
        builder: (_) => MistakeCropPage(rawPath: raw!, outName: '${_stem}_$role', label: role == 'q' ? _s('题干', 'Question') : _s('答案', 'Answer')),
      ),
    );
    if (!mounted || name == null) return;
    setState(() {
      if (role == 'q') {
        _promptImage = name;
      } else {
        _answerImage = name;
      }
    });
  }

  Future<void> _imageActions(String role) async {
    final String current = role == 'q' ? _promptImage : _answerImage;
    if (current.isEmpty) {
      await _pickImage(role);
      return;
    }
    final String? action = await showAppSheet<String>(
      context,
      title: role == 'q' ? _s('题干图', 'Question image') : _s('答案图', 'Answer image'),
      children: <Widget>[
        SheetRow(title: _s('看大图', 'View full size'), subtitle: _s('全屏看这张图，双指可缩放', 'Full screen, pinch to zoom'), onTap: () => Navigator.of(context).pop('view')),
        const SheetGap(),
        SheetRow(title: _s('重新拍 / 选一张', 'Retake or pick another'), subtitle: _s('替换后会重新走裁剪压缩', 'The replacement goes through cropping and compression'), onTap: () => Navigator.of(context).pop('replace')),
        const SheetGap(),
        SheetRow(title: _s('移除这张图', 'Remove this image'), danger: true, onTap: () => Navigator.of(context).pop('remove')),
      ],
    );
    if (!mounted || action == null) return;
    if (action == 'replace') {
      await _pickImage(role);
    } else if (action == 'remove') {
      setState(() {
        if (role == 'q') {
          _promptImage = '';
        } else {
          _answerImage = '';
        }
      });
    } else if (action == 'view') {
      final String? path = await MistakeNative.pathOf(current);
      if (!mounted) return;
      if (path == null || !File(path).existsSync()) {
        AppToast.show(context, SnackBar(content: Text(_s('这张图在本地找不到了', 'This image is missing on this device'))));
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (BuildContext ctx) => Dialog(
          insetPadding: const EdgeInsets.all(12),
          backgroundColor: Colors.black,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ),
              Flexible(child: InteractiveViewer(minScale: 1, maxScale: 4, child: Image.file(File(path)))),
            ],
          ),
        ),
      );
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    final String subject = _subjectToStore(_subject.text.trim());
    final String question = _question.text.trim();
    if (_promptImage.isEmpty && question.isEmpty) {
      _toast(_s('题干至少要有图或文字，不然重做时没东西可看', 'The question needs an image or text, otherwise the redo has nothing to show'));
      return;
    }
    if (_answerImage.isEmpty && _answerText.text.trim().isEmpty) {
      _toast(_s('答案也要有一张图或一段文字，重做时才翻得开', 'The answer needs an image or text so the redo can reveal it'));
      return;
    }
    if (_isNew && MistakeStore.instance.total >= MistakeStore.maxItems) {
      _toast(_s('已经存了 ${MistakeStore.maxItems} 道题，先清掉一些再录', '${MistakeStore.maxItems} items stored; delete some before adding more'));
      return;
    }
    setState(() => _busy = true);
    final List<String> tags = _tags.text
        .split(RegExp(r'[,，、\s]+'))
        .map((String e) => e.trim())
        .where((String e) => e.isNotEmpty)
        .toList();
    final String title = _title.text.trim().isEmpty
        ? MistakeEngine.suggestedTitle(
            question: question,
            subject: subject,
            chapter: _chapter.text.trim(),
            now: widget.item?.createdAt ?? DateTime.now(),
          )
        : _title.text.trim();

    try {
      if (_isNew) {
        await MistakeStore.instance.add(
          title: title,
          subject: subject,
          chapter: _chapter.text.trim(),
          tags: tags,
          cause: _cause,
          question: question,
          promptImage: _promptImage,
          answerImage: _answerImage,
          answerText: _answerText.text.trim(),
          note: _note.text.trim(),
        );
      } else {
        await MistakeStore.instance.update(
          widget.item!.copyWith(
            title: title,
            subject: subject,
            chapter: _chapter.text.trim(),
            tags: tags,
            cause: _cause,
            question: question,
            promptImage: _promptImage,
            answerImage: _answerImage,
            answerText: _answerText.text.trim(),
            note: _note.text.trim(),
          ),
        );
      }
      MistakeReminder.sync(MistakeStore.instance, force: true);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast(_s('保存失败：$error', 'Save failed: $error'));
    }
  }

  Future<void> _delete() async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(_s('删掉这道题？', 'Delete this item?')),
        content: Text(_s('题目和它引用的图片会一起删掉，不能撤销。', 'The item and the images it uses are deleted together, and it cannot be undone.')),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(_s('留着', 'Keep'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(_s('删掉', 'Delete'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await MistakeStore.instance.delete(widget.item!.id);
    MistakeReminder.sync(MistakeStore.instance, force: true);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Future<void> _reArm() async {
    await MistakeStore.instance.reArm(widget.item!.id);
    MistakeReminder.sync(MistakeStore.instance, force: true);
    if (!mounted) return;
    _toast(_s('已重新加入复习：三天后再做', 'Back in the review queue: redo in three days'));
    Navigator.of(context).pop(true);
  }

  void _toast(String text) {
    AppToast.show(context, SnackBar(content: Text(text), duration: const Duration(milliseconds: 2200)));
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ModuleTopBar(
              title: _isNew ? _s('录入错题', 'Add mistake') : _s('编辑错题', 'Edit mistake'),
              actions: <Widget>[
                if (!_isNew)
                  IconButton(
                    key: const ValueKey<String>('mistake_delete'),
                    onPressed: _busy ? null : _delete,
                    tooltip: _s('删除这道题', 'Delete this item'),
                    icon: Icon(Icons.delete_outline_rounded, size: 20, color: palette.danger),
                    constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                    padding: EdgeInsets.zero,
                  ),
                const SizedBox(width: 8),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: <Widget>[
                  _label(_s('题干', 'Question'), _s('拍一张、选一张，或者直接打字（图优先）', 'Photograph, pick, or type; images come first')),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _ImageSlot(
                          role: 'q',
                          label: _s('题干图', 'Question image'),
                          image: _promptImage,
                          onTap: () => _imageActions('q'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ImageSlot(
                          role: 'a',
                          label: _s('答案图', 'Answer image'),
                          image: _answerImage,
                          onTap: () => _imageActions('a'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const ValueKey<String>('mistake_question'),
                    controller: _question,
                    minLines: 2,
                    maxLines: 6,
                    style: TextStyle(fontSize: 14, color: palette.textPrimary),
                    decoration: _decoration(_s('题干文字（没有题干图时必填）', 'Question text (required when there is no image)')),
                  ),
                  const SizedBox(height: 18),

                  _label(_s('答案', 'Answer'), _s('答案图或文字；重做时先遮住这里', 'Answer image or text; hidden until revealed in the redo')),
                  TextField(
                    key: const ValueKey<String>('mistake_answer'),
                    controller: _answerText,
                    minLines: 3,
                    maxLines: 10,
                    style: TextStyle(fontSize: 14, color: palette.textPrimary),
                    decoration: _decoration(_s('正确解法 / 关键步骤 / 需要记住的点', 'Correct method / key steps / points to remember')),
                  ),
                  const SizedBox(height: 18),

                  _label(_s('归类', 'Filed under'), _s('科目可空（空着归到「未分科目」），章节与标签也可空', 'Subject, chapter and tags are all optional')),
                  TextField(
                    key: const ValueKey<String>('mistake_title'),
                    controller: _title,
                    style: TextStyle(fontSize: 14, color: palette.textPrimary),
                    decoration: _decoration(_s('标题（不填就从题干自动取）', 'Title (taken from the question if left empty)')),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          key: const ValueKey<String>('mistake_subject'),
                          controller: _subject,
                          style: TextStyle(fontSize: 14, color: palette.textPrimary),
                          decoration: _decoration(_s('科目', 'Subject')),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          key: const ValueKey<String>('mistake_chapter'),
                          controller: _chapter,
                          style: TextStyle(fontSize: 14, color: palette.textPrimary),
                          decoration: _decoration(_s('章节 / 知识点', 'Chapter / topic')),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 34,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: <Widget>[
                        for (final String s in _subjects())
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: _SmallChip(
                              label: MistakeEngine.subjectLabel(s),
                              selected: _subject.text.trim() == MistakeEngine.subjectLabel(s),
                              onTap: () => setState(() => _subject.text = MistakeEngine.subjectLabel(s)),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const ValueKey<String>('mistake_tags'),
                    controller: _tags,
                    style: TextStyle(fontSize: 14, color: palette.textPrimary),
                    decoration: _decoration(_s('标签，用顿号或逗号隔开（期中、压轴题…）', 'Tags separated by commas (midterm, last problem…)')),
                  ),
                  const SizedBox(height: 18),

                  _label(_s('错因', 'Cause'), _s('重做时先看这一栏，知道该补什么', 'Check this during the redo to know what to fix')),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final MistakeCause c in MistakeCause.values)
                        _SmallChip(label: c.label, selected: _cause == c, onTap: () => setState(() => _cause = c)),
                    ],
                  ),
                  const SizedBox(height: 18),

                  _label(_s('复盘', 'Review note'), _s('为什么错、下次怎么避免（可空）', 'Why it went wrong and how to avoid it; optional')),
                  TextField(
                    key: const ValueKey<String>('mistake_note'),
                    controller: _note,
                    minLines: 2,
                    maxLines: 6,
                    style: TextStyle(fontSize: 14, color: palette.textPrimary),
                    decoration: _decoration(_s('比如「顶点式记反了，先写配方再代入」', 'e.g. “mixed up the vertex form; complete the square first”')),
                  ),
                  if (!_isNew && widget.item!.mastered) ...<Widget>[
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _reArm,
                      icon: const Icon(Icons.replay_rounded, size: 18),
                      label: Text(_s('已掌握，重新练习', 'Mastered; practise again')),
                    ),
                  ],
                  const SizedBox(height: 22),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      key: const ValueKey<String>('mistake_save'),
                      onPressed: _busy ? null : _save,
                      child: Text(_busy ? _s('保存中…', 'Saving…') : (_isNew ? _s('存下这道题', 'Save this item') : _s('保存修改', 'Save changes'))),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _s('第一次复习排在三天后，第二次一周后；两次都「会了」就标掌握。', 'First review three days out, second a week later; two passes mark it mastered.'),
                    style: TextStyle(fontSize: 11, height: 1.5, color: palette.textTertiary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String title, String hint) {
    final AppPalette palette = paletteOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: palette.textPrimary),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              hint,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: palette.textTertiary),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _decoration(String hint) {
    final AppPalette palette = paletteOf(context);
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 13, color: palette.textTertiary),
      filled: true,
      fillColor: palette.surfaceContainer,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: palette.cardStroke),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: palette.cardStroke),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: palette.brandBlue.withValues(alpha: 0.55)),
      ),
    );
  }
}

class _ImageSlot extends StatelessWidget {
  const _ImageSlot({required this.role, required this.label, required this.image, required this.onTap});

  final String role;
  final String label;
  final String image;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return AspectRatio(
      aspectRatio: 1.15,
      child: Material(
        color: palette.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: ValueKey<String>('mistake_image_$role'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.cardStroke),
            ),
            child: image.isEmpty
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(Icons.add_a_photo_outlined, size: 24, color: palette.textSecondary),
                      const SizedBox(height: 6),
                      Text(label, style: TextStyle(fontSize: 12, color: palette.textSecondary)),
                      const SizedBox(height: 2),
                      Text(_s('拍 / 选 / 粘贴', 'Take / pick / paste'), style: TextStyle(fontSize: 10, color: palette.textTertiary)),
                    ],
                  )
                : Stack(
                    children: <Widget>[
                      Positioned.fill(
                        child: MistakeImage(name: image, width: double.infinity, height: double.infinity, radius: 14),
                      ),
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(_s('换图', 'Replace'), style: TextStyle(fontSize: 10, color: Colors.white.withValues(alpha: 0.9))),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _SmallChip extends StatelessWidget {
  const _SmallChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Material(
      color: selected ? palette.brandBlue.withValues(alpha: 0.12) : palette.surfaceContainer,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? palette.brandBlue.withValues(alpha: 0.55) : palette.cardStroke),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? palette.brandBlueDark : palette.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

