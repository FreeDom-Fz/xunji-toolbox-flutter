import 'package:flutter/material.dart';

import '../../i18n/app_language.dart';
import '../../theme/app_theme.dart';
import '../engine/memo_engine.dart';

bool get _en => LanguageStore.instance.isEnglish;

String _s(String zh, String en) => _en ? en : zh;

/// 新建待办面板的返回值
class MemoTodoDraft {
  const MemoTodoDraft({required this.text, this.dueAt});

  final String text;
  final DateTime? dueAt;
}

/// 新建 / 编辑待办：一行内容 + 可选截止时间
Future<MemoTodoDraft?> showMemoTodoSheet(
  BuildContext context, {
  MemoTodoDraft? initial,
}) {
  return showModalBottomSheet<MemoTodoDraft>(
    context: context,
    backgroundColor: paletteOf(context).sheetBg,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (BuildContext context) => _MemoTodoSheet(initial: initial),
  );
}

class _MemoTodoSheet extends StatefulWidget {
  const _MemoTodoSheet({this.initial});

  final MemoTodoDraft? initial;

  @override
  State<_MemoTodoSheet> createState() => _MemoTodoSheetState();
}

class _MemoTodoSheetState extends State<_MemoTodoSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial?.text ?? '',
  );
  DateTime? _due;

  @override
  void initState() {
    super.initState();
    _due = widget.initial?.dueAt;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pickDue() async {
    final DateTime? picked = await pickMemoDateTime(context, initial: _due);
    if (picked != null && mounted) setState(() => _due = picked);
  }

  void _submit() {
    final String text = _controller.text.trim();
    if (text.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pop(MemoTodoDraft(text: text, dueAt: _due));
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final double keyboard = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 16 + keyboard),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: palette.textTertiary.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            widget.initial == null
                ? _s('新建待办', 'New to-do')
                : _s('编辑待办', 'Edit to-do'),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey<String>('memo_todo_input'),
            controller: _controller,
            autofocus: true,
            minLines: 1,
            maxLines: 4,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            style: TextStyle(fontSize: 15, color: palette.textPrimary),
            decoration: InputDecoration(
              hintText: _s('要做什么？', 'What needs doing?'),
              hintStyle: TextStyle(fontSize: 15, color: palette.textTertiary),
              filled: true,
              fillColor: palette.surfaceContainer,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: palette.cardStroke),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: palette.cardStroke),
              ),
            ),
          ),
          const SizedBox(height: 10),
          InkWell(
            key: const ValueKey<String>('memo_todo_due_row'),
            onTap: _pickDue,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.notifications_active_outlined,
                    size: 18,
                    color: palette.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _due == null
                          ? _s('不设截止时间', 'No due time')
                          : (_en
                                ? '${MemoEngine.dueText(_due!)} reminder'
                                : '${MemoEngine.dueText(_due!)} 提醒'),
                      style: TextStyle(
                        fontSize: 13,
                        color: _due == null
                            ? palette.textSecondary
                            : palette.textPrimary,
                      ),
                    ),
                  ),
                  if (_due != null)
                    IconButton(
                      tooltip: _s('清除截止时间', 'Clear due time'),
                      icon: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: palette.textTertiary,
                      ),
                      onPressed: () => setState(() => _due = null),
                    )
                  else
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: palette.textTertiary,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(_s('取消', 'Cancel')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  key: const ValueKey<String>('memo_todo_save'),
                  onPressed: _submit,
                  child: Text(_s('保存', 'Save')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 先选日期再选时间，返回精确到分钟的截止时间
Future<DateTime?> pickMemoDateTime(
  BuildContext context, {
  DateTime? initial,
}) async {
  final DateTime now = DateTime.now();
  final DateTime start = initial ?? now;
  final DateTime? day = await showDatePicker(
    context: context,
    initialDate: start,
    firstDate: DateTime(now.year - 3),
    lastDate: DateTime(now.year + 10),
    helpText: _s('选择截止日期', 'Pick a due date'),
  );
  if (day == null) return null;
  if (!context.mounted) return null;
  final TimeOfDay? time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial ?? now),
    helpText: _s('选择截止时间', 'Pick a due time'),
  );
  if (time == null) return null;
  return DateTime(day.year, day.month, day.day, time.hour, time.minute);
}
