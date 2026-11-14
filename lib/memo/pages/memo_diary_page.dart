import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../data/memo_store.dart';
import '../engine/memo_engine.dart';
import '../models/memo_models.dart';
import '../widgets/memo_widgets.dart';

/// 日记：独立编辑页，可选标题，一天可以写多篇
///
/// 正文一样是边写边存（防抖 600ms），标题留空就用正文首行当标题；
/// 正文与标题都为空时退出不落记录。
class MemoDiaryPage extends StatefulWidget {
  const MemoDiaryPage({super.key, this.initial});

  final MemoItem? initial;

  @override
  State<MemoDiaryPage> createState() => _MemoDiaryPageState();
}

class _MemoDiaryPageState extends State<MemoDiaryPage> {
  late final TextEditingController _title = TextEditingController(text: widget.initial?.title ?? '');
  late final TextEditingController _body = TextEditingController(text: widget.initial?.text ?? '');
  final FocusNode _bodyFocus = FocusNode();
  Timer? _debounce;

  String? _id;
  DateTime? _createdAt;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _id = widget.initial?.id;
    _createdAt = widget.initial?.createdAt;
    _title.addListener(_onChanged);
    _body.addListener(_onChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_body.text.isEmpty) _bodyFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _title.removeListener(_onChanged);
    _body.removeListener(_onChanged);
    _title.dispose();
    _body.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  bool get _blank => _title.text.trim().isEmpty && _body.text.trim().isEmpty;

  void _onChanged() {
    if (_blank) {
      setState(() => _dirty = false);
      return;
    }
    setState(() => _dirty = true);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), _flush);
  }

  Future<void> _flush() async {
    if (_blank) return;
    final DateTime now = DateTime.now();
    final String id = _id ?? MemoEngine.newId();
    final DateTime created = _createdAt ?? now;
    final MemoItem item = MemoItem(
      id: id,
      kind: MemoKind.diary,
      title: _title.text.trim(),
      text: _body.text,
      createdAt: created,
      updatedAt: now,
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

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final DateTime? created = _createdAt;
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
                subtitle: created == null ? '今天' : MemoEngine.dateText(created),
                onBack: _close,
                actions: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Center(
                      child: Text(
                        _dirty ? '正在保存…' : '已自动保存',
                        style: TextStyle(fontSize: 11, color: _dirty ? palette.textSecondary : palette.textTertiary),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
                child: TextField(
                  key: const ValueKey<String>('memo_diary_title'),
                  controller: _title,
                  textInputAction: TextInputAction.next,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: palette.textPrimary),
                  decoration: InputDecoration(
                    hintText: '标题（可以不写）',
                    hintStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: palette.textTertiary),
                    border: InputBorder.none,
                    isCollapsed: true,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
                child: Divider(height: 1, color: palette.cardStroke),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
                  child: TextField(
                    key: const ValueKey<String>('memo_diary_body'),
                    controller: _body,
                    focusNode: _bodyFocus,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    keyboardType: TextInputType.multiline,
                    style: TextStyle(fontSize: 15, height: 1.7, color: palette.textPrimary),
                    cursorColor: palette.brandBlue,
                    decoration: InputDecoration(
                      hintText: '今天发生了什么？',
                      hintStyle: TextStyle(fontSize: 15, color: palette.textTertiary),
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
                      child: Text('同一天可以写多篇，按日期归档', style: TextStyle(fontSize: 11, color: palette.textTertiary)),
                    ),
                    Text(
                      '${_body.text.characters.length} 字',
                      style: TextStyle(fontSize: 11, color: palette.textTertiary),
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
