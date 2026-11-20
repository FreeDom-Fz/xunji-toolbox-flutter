import 'dart:async';

import 'package:flutter/material.dart';

import '../../i18n/app_language.dart';
import '../../theme/app_theme.dart';
import '../data/memo_store.dart';
import '../engine/memo_engine.dart';
import '../models/memo_models.dart';
import '../widgets/memo_widgets.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 随手记：进页面就是光标 + 键盘，边写边存，没有保存按钮
///
/// - 第一次输入非空内容时才落一条记录，空着退出不会留下垃圾；
/// - 每次改动防抖 500ms 写盘，顶栏状态跟着从「正在输入」变「已自动保存」；
/// - 已有记录再进来是接着编辑，[initial] 就是那一条。
class MemoQuickPage extends StatefulWidget {
  const MemoQuickPage({super.key, this.initial});

  final MemoItem? initial;

  @override
  State<MemoQuickPage> createState() => _MemoQuickPageState();
}

class _MemoQuickPageState extends State<MemoQuickPage> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial?.text ?? '',
  );
  final FocusNode _focus = FocusNode();
  Timer? _debounce;

  /// 当前在编辑的记录 id：第一次落盘时生成，之后原地更新
  String? _id;
  DateTime? _createdAt;
  DateTime? _updatedAt;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _id = widget.initial?.id;
    _createdAt = widget.initial?.createdAt;
    _updatedAt = widget.initial?.updatedAt;
    _controller.addListener(_onChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.removeListener(_onChanged);
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged() {
    final String text = _controller.text;
    if (text.trim().isEmpty) {
      setState(() => _dirty = false);
      return;
    }
    setState(() => _dirty = true);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _flush);
  }

  Future<void> _flush() async {
    final String text = _controller.text;
    if (text.trim().isEmpty) return;
    final DateTime now = DateTime.now();
    final String id = _id ?? MemoEngine.newId();
    final DateTime created = _createdAt ?? now;
    final MemoItem item = MemoItem(
      id: id,
      kind: MemoKind.quick,
      text: text,
      createdAt: created,
      updatedAt: now,
    );
    _id = id;
    _createdAt = created;
    _updatedAt = now;
    await MemoStore.instance.upsert(item, touch: false);
    if (mounted) setState(() => _dirty = false);
  }

  Future<void> _close() async {
    _debounce?.cancel();
    final String text = _controller.text;
    final String? id = _id;
    if (text.trim().isEmpty) {
      // 内容被清空：已有记录进回收站，没有记录就什么都不留
      if (id != null) await MemoStore.instance.moveToTrash(id);
    } else {
      await _flush();
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final String status = _dirty
        ? _s('正在保存…', 'Saving…')
        : _s('已自动保存', 'Saved');
    final DateTime? updated = _updatedAt;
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
                title: _s('随手记', 'Quick note'),
                subtitle: updated == null
                    ? null
                    : MemoEngine.stampText(updated),
                onBack: _close,
                actions: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Center(
                      child: Text(
                        status,
                        key: const ValueKey<String>('memo_quick_status'),
                        style: TextStyle(
                          fontSize: 11,
                          color: _dirty
                              ? palette.textSecondary
                              : palette.textTertiary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
                  child: TextField(
                    key: const ValueKey<String>('memo_quick_field'),
                    controller: _controller,
                    focusNode: _focus,
                    autofocus: true,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    keyboardType: TextInputType.multiline,
                    style: TextStyle(
                      fontSize: 15.5,
                      height: 1.65,
                      color: palette.textPrimary,
                    ),
                    cursorColor: palette.brandBlue,
                    decoration: InputDecoration(
                      hintText: _s(
                        '想到什么就写什么，会自动保存',
                        'Write it down; it saves itself',
                      ),
                      hintStyle: TextStyle(
                        fontSize: 15.5,
                        color: palette.textTertiary,
                      ),
                      border: InputBorder.none,
                      isCollapsed: true,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        _s(
                          '纯文本 · 本地加密 · 无保存按钮',
                          'Plain text · encrypted locally · no save button',
                        ),
                        style: TextStyle(
                          fontSize: 11,
                          color: palette.textTertiary,
                        ),
                      ),
                    ),
                    Text(
                      _en
                          ? '${_controller.text.characters.length} chars'
                          : '${_controller.text.characters.length} 字',
                      style: TextStyle(
                        fontSize: 11,
                        color: palette.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
