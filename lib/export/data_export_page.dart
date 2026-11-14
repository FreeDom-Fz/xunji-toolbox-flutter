import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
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
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            path == null
                ? '${kind.label}${format.label}没有生成成功，再试一次'
                : '${kind.label}${format.label}已生成，在分享面板里选保存位置或发给其他 App',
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
            const ModuleTopBar(title: '数据导出', subtitle: '四类数据 · 明文文件 · 只在本机生成'),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                      children: <Widget>[
                        _introCard(palette),
                        const SizedBox(height: 12),
                        for (final DataExportKind kind in DataExportService.kinds) ...<Widget>[
                          _moduleCard(palette, kind),
                          const SizedBox(height: 10),
                        ],
                        const SizedBox(height: 6),
                        _rulesCard(palette),
                        const SizedBox(height: 16),
                        Text(
                          '专注、工时与体重训练这次不纳入：它们还没有稳定的明细字段口径，'
                          '先做有把握的四类，避免导出来的表格自己都对不上。',
                          style: TextStyle(fontSize: 11, height: 1.6, color: palette.textTertiary),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _introCard(AppPalette palette) {
    return ModuleCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '一次导出一个模块',
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: palette.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            'CSV 给 Excel / WPS 看，JSON 保留完整字段。同一个模块的两种格式任选，'
            '不用为了导出再把数据录一遍。',
            style: TextStyle(fontSize: 12, height: 1.6, color: palette.textSecondary),
          ),
        ],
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
          Text(kind.description, style: TextStyle(fontSize: 11.5, height: 1.6, color: palette.textTertiary)),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              for (final DataExportFormat format in DataExportFormat.values) ...<Widget>[
                Expanded(child: _formatButton(palette, kind, format, busy)),
                if (format == DataExportFormat.csv) const SizedBox(width: 8),
              ],
            ],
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
    return ModuleCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '导出前要知道的三件事',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: palette.textPrimary),
          ),
          const SizedBox(height: 8),
          _rule(palette, '1', '文件是明文。导出后谁拿到文件都能直接看，别随手发到公开群里。'),
          _rule(palette, '2', 'CSV 带 UTF-8 BOM，首行是列名；用 Excel / WPS 双击打开不会乱码。'),
          _rule(palette, '3', '要加密、要换机整体恢复，请走「备份与迁移」，那条链路才处理口令和图片。'),
        ],
      ),
    );
  }

  Widget _rule(AppPalette palette, String index, String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: palette.surfaceContainer, borderRadius: BorderRadius.circular(9)),
            child: Text(
              index,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: palette.brandBlueDark),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 11.5, height: 1.6, color: palette.textSecondary)),
          ),
        ],
      ),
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
    }
  }
}
