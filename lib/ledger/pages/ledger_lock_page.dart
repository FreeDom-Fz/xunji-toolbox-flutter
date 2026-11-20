import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../data/ledger_store.dart';
import '../models/ledger_models.dart';
import '../services/ledger_native.dart';
import 'ledger_edit_page.dart';
import 'ledger_page.dart';
import '../../i18n/tr.dart';

/// 账本锁：进记账前先过指纹/面容，失败就停在锁屏，不把账单露在外面
class LedgerLockPage extends StatefulWidget {
  const LedgerLockPage({super.key, this.initialType, this.initialEntryId = '', this.focusEntryId = ''});

  final EntryType? initialType;

  /// 搜索直达时，解锁后直接展开这一笔
  final String initialEntryId;

  /// 记录页时间线进来时，解锁后定位到这一笔并亮一下
  final String focusEntryId;

  @override
  State<LedgerLockPage> createState() => _LedgerLockPageState();
}

class _LedgerLockPageState extends State<LedgerLockPage> {
  bool _checking = true;
  bool _available = false;
  bool _failed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final bool available = await LedgerNative.isBiometricAvailable();
    if (!mounted) return;
    setState(() {
      _available = available;
      _checking = false;
    });
    if (available) {
      await _authenticate();
    }
  }

  Future<void> _authenticate() async {
    setState(() {
      _failed = false;
      _error = null;
    });
    final String failText = tr(context, '没解锁成功，可以再试一次');
    final bool ok = await LedgerNative.authenticate(
      title: tr(context, '解锁记账'),
      subtitle: tr(context, '验证指纹或面容后查看账单'),
    );
    if (!mounted) return;
    if (ok) {
      _enter();
    } else {
      setState(() {
        _failed = true;
        _error = failText;
      });
    }
  }

  void _enter() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => widget.initialType == null
            ? LedgerPage(initialEntryId: widget.initialEntryId, focusEntryId: widget.focusEntryId)
            : LedgerEditPage(initialType: widget.initialType!, fromShortcut: true),
      ),
    );
  }

  Future<void> _disableLockAndEnter() async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr(ctx, '这一步会关掉账本锁')),
        content: Text(tr(ctx, '当前设备没有可用的指纹或面容识别。关掉锁以后，谁拿到手机都能直接看账单；之后在「记账设置」里可以重新打开。')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr(ctx, '先不关'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(tr(ctx, '关掉并进入'))),
        ],
      ),
    );
    if (ok != true) return;
    await LedgerStore.instance.setLockEnabled(false);
    if (!mounted) return;
    _enter();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Scaffold(
      backgroundColor: palette.surface,
      appBar: AppBar(
        backgroundColor: palette.surface,
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: () => Navigator.of(context).pop()),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 76,
                width: 76,
                decoration: BoxDecoration(color: palette.iconTileBg, shape: BoxShape.circle),
                child: Icon(Icons.lock_outline_rounded, size: 34, color: palette.brandBlue),
              ),
              const SizedBox(height: 18),
              Text(
                tr(context, '记账已上锁'),
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: palette.textPrimary),
              ),
              const SizedBox(height: 8),
              Text(
                _checking
                    ? tr(context, '正在检查设备解锁能力…')
                    : (_available
                        ? tr(context, '请验证指纹或面容进入')
                        : tr(context, '这台设备没有可用的指纹 / 面容识别')),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: palette.textSecondary),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: TextStyle(fontSize: 12.5, color: palette.danger)),
              ],
              const SizedBox(height: 26),
              if (_available && !_checking)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const ValueKey<String>('ledger_unlock'),
                    onPressed: _authenticate,
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.brandBlue,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(_failed ? tr(context, '再试一次') : tr(context, '验证并进入')),
                  ),
                ),
              if (!_available && !_checking) ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const ValueKey<String>('ledger_unlock_fallback'),
                    onPressed: _disableLockAndEnter,
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.brandBlue,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(tr(context, '关掉账本锁并进入')),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  tr(context, '想保留上锁：去系统设置里录入指纹或面容，再回来验证'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: palette.textTertiary),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
