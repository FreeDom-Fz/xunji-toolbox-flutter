import 'package:flutter/material.dart';

import '../i18n/app_language.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/module_ui.dart';
import 'data_export_service.dart';

/// 「我的 → 导出数据」：把账本、便签、倒计时、错题本收在一个入口里
///
/// 只做明文 CSV / JSON，不加密、不上传；加密整机搬家仍走「备份与迁移」。
class DataExportPage extends StatefulWidget {
  const DataExportPage({super.key});

  @override
  State<DataExportPage> createState() => _DataExportPageState();
}

class _DataExportPageState extends State<DataExportPage> {
  bool _loading = true;
  DataExportKind? _busyKind;
  DataExportFormat? _busyFormat;

  bool get _en => LanguageStore.instance.isEnglish;
  String _s(String zh, String en) => _en ? en : zh;

  bool get _busy => _busyKind != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await DataExportService.ensureLoaded();
    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _share(DataExportKind kind, DataExportFormat format) async {
    if (_busy) return;
    setState(() {
      _busyKind = kind;
      _busyFormat = format;
    });
    final String? path = await DataExportService.share(kind, format);
    if (!mounted) return;
    setState(() {
      _busyKind = null;
      _busyFormat = null;
    });
    AppToast.show(context,
        SnackBar(
          content: Text(
            path == null
                ? _s('${kind.label}${format.label}没有生成成功，再试一次',
                    'Could not create the ${kind.label} ${format.label} file. Try again.')
                : _s('${kind.label}${format.label}已生成，在分享面板里选保存位置或发给其他 App',
                    'The ${kind.label} ${format.label} file is ready. Choose where to save it or which app to send it to.'),
          ),
          duration: const Duration(milliseconds: 2200),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            ModuleTopBar(title: _s('数据导出', 'Export data')),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                      children: <Widget>[
                        for (final DataExportKind kind in DataExportService.kinds) ...<Widget>[
                          _moduleCard(palette, kind),
                          const SizedBox(height: 10),
                        ],
                        const SizedBox(height: 6),
                        _rulesCard(palette),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _moduleCard(AppPalette palette, DataExportKind kind) {
    final bool busy = _busyKind == kind;
    return ModuleCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: palette.iconTileBg, borderRadius: BorderRadius.circular(10)),
                child: Icon(_iconOf(kind), size: 19, color: palette.brandBlueDark),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      kind.label,
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: palette.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      DataExportService.summaryOf(kind),
                      style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
                    ),
                  ],
                ),
              ),
              if (busy)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: palette.brandBlue),
                ),
            ],
          ),
          const SizedBox(height: 8),
          // 每类能出的格式不一样（两到三种），按两个一行折下去，窄屏不挤
          for (int i = 0; i < DataExportService.formatsOf(kind).length; i += 2)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: _formatButton(
                      palette,
                      kind,
                      DataExportService.formatsOf(kind)[i],
                      busy,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DataExportService.formatsOf(kind).length > i + 1
                        ? _formatButton(
                            palette,
                            kind,
                            DataExportService.formatsOf(kind)[i + 1],
                            busy,
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _formatButton(AppPalette palette, DataExportKind kind, DataExportFormat format, bool busy) {
    final bool active = _busyKind == kind && _busyFormat == format;
    return SizedBox(
      height: 40,
      child: OutlinedButton(
        key: ValueKey<String>('data_export_${kind.name}_${format.name}'),
        onPressed: busy ? null : () => _share(kind, format),
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.brandBlueDark,
          side: BorderSide(color: active ? palette.brandBlue : palette.cardStroke, width: active ? 1.4 : 1),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          padding: EdgeInsets.zero,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              format.label,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: palette.brandBlueDark),
            ),
            const SizedBox(width: 6),
            Text(format.hint, style: TextStyle(fontSize: 10, color: palette.textTertiary)),
          ],
        ),
      ),
    );
  }

  Widget _rulesCard(AppPalette palette) {
    return Text(
      _s('导出文件是明文，注意保存与分享范围。',
          'Export files are plain text; mind where you save them and who you share them with.'),
      style: TextStyle(fontSize: 11.5, color: palette.textTertiary),
    );
  }

  IconData _iconOf(DataExportKind kind) {
    switch (kind) {
      case DataExportKind.ledger:
        return Icons.receipt_long_rounded;
      case DataExportKind.memo:
        return Icons.edit_note_rounded;
      case DataExportKind.countdown:
        return Icons.event_note_rounded;
      case DataExportKind.mistake:
        return Icons.menu_book_rounded;
      case DataExportKind.tax:
        return Icons.calculate_rounded;
    }
  }
}
