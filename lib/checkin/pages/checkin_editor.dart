import 'package:flutter/material.dart';

import '../../i18n/app_language.dart';
import '../../theme/app_theme.dart';
import '../models/checkin_models.dart';
import 'checkin_icons.dart';

bool get _en => LanguageStore.instance.isEnglish;
String _s(String zh, String en) => _en ? en : zh;

/// 新建 / 编辑打卡项的底部弹层
Future<CheckInDraft?> showCheckInEditor(BuildContext context, {CheckInHabit? habit}) {
  final AppPalette palette = paletteOf(context);
  return showModalBottomSheet<CheckInDraft>(
    context: context,
    isScrollControlled: true,
    backgroundColor: palette.sheetBg,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (BuildContext sheetContext) => _CheckInEditorSheet(habit: habit),
  );
}

class _CheckInEditorSheet extends StatefulWidget {
  const _CheckInEditorSheet({this.habit});

  final CheckInHabit? habit;

  @override
  State<_CheckInEditorSheet> createState() => _CheckInEditorSheetState();
}

class _CheckInEditorSheetState extends State<_CheckInEditorSheet> {
  late final TextEditingController _controller = TextEditingController(text: widget.habit?.name ?? '');
  late String _icon = widget.habit?.icon ?? checkInIconKeys.first;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final String name = _controller.text.trim();
    if (name.isEmpty) return;
    Navigator.of(context).pop(CheckInDraft(name: name, icon: _icon));
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final double keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: EdgeInsets.only(bottom: keyboard),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              margin: const EdgeInsets.only(top: 10),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: palette.textTertiary.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  widget.habit == null
                      ? _s('新建打卡', 'New check-in')
                      : _s('编辑打卡', 'Edit check-in'),
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.textPrimary),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: <Widget>[
                  _IconPreview(iconKey: _icon),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      key: const ValueKey<String>('checkin_name'),
                      controller: _controller,
                      autofocus: true,
                      maxLength: 24,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _save(),
                      style: TextStyle(fontSize: 15, color: palette.textPrimary),
                      decoration: InputDecoration(
                        hintText: _s('打卡项名称', 'Check-in name'),
                        counterText: '',
                        filled: true,
                        fillColor: palette.searchBarBg,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: palette.brandBlue.withValues(alpha: 0.55)),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 9),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(_s('选个图标', 'Pick an icon'), style: TextStyle(fontSize: 12, color: palette.textTertiary)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  for (final String key in checkInIconKeys)
                    _IconChoice(iconKey: key, selected: key == _icon, onTap: () => setState(() => _icon = key)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              child: SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton(
                  key: const ValueKey<String>('checkin_save'),
                  onPressed: _save,
                  child: Text(_s('保存', 'Save')),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconPreview extends StatelessWidget {
  const _IconPreview({required this.iconKey});

  final String iconKey;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        gradient: LinearGradient(colors: <Color>[palette.brandBlue, palette.brandBlueDark]),
        boxShadow: <BoxShadow>[
          BoxShadow(color: palette.brandBlue.withValues(alpha: 0.26), blurRadius: 14, offset: const Offset(0, 5)),
        ],
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        transitionBuilder: (Widget child, Animation<double> animation) =>
            ScaleTransition(scale: animation, child: child),
        child: Icon(checkInIconOf(iconKey), key: ValueKey<String>('preview_$iconKey'), size: 24, color: Colors.white),
      ),
    );
  }
}

class _IconChoice extends StatelessWidget {
  const _IconChoice({required this.iconKey, required this.selected, required this.onTap});

  final String iconKey;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        key: ValueKey<String>('checkin_icon_$iconKey'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            color: selected ? null : palette.surfaceContainer,
            gradient: selected ? LinearGradient(colors: <Color>[palette.brandBlue, palette.brandBlueDark]) : null,
            border: Border.all(color: selected ? palette.brandBlue : palette.cardStroke, width: selected ? 1.2 : 1),
            boxShadow: selected
                ? <BoxShadow>[
                    BoxShadow(
                      color: palette.brandBlue.withValues(alpha: 0.24),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Icon(checkInIconOf(iconKey), size: 22, color: selected ? Colors.white : palette.textSecondary),
        ),
      ),
    );
  }
}
