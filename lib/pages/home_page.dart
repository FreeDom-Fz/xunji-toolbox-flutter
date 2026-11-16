import 'package:flutter/material.dart';

import '../calc/pages/calc_hub_page.dart';
import '../checkin/checkin_router.dart';
import '../focus/focus_router.dart';
import '../hash_tool/pages/hash_page.dart';
import '../ledger/ledger_router.dart';
import '../memo/memo_router.dart';
import '../search/search_page.dart';
import '../theme/app_theme.dart';
import '../vault/pages/vault_page.dart';
import 'all_records_page.dart';
import 'cognition_tree_page.dart';

/// 主页：置顶标题栏（左软件名 / 右侧留给浮动的主题按钮）+ 入口
///
/// 主线是「记录与回看」：认知 Tree 做主入口，记账 / 打卡 / 专注 / 便签
/// 做四个快捷入口，其余记录模块收进「全部记录」。工具只留底部一行，
/// 不再和记录模块同权重。
class HomePage extends StatefulWidget {
  const HomePage({super.key, this.homeOffset});

  /// 换肤时旧场景与新场景各有一份首页。两条滚动位置通过同一个 notifier 同步，
  /// 否则扩散层会从顶部起跳，主题提交后再跳回原来的底部位置。
  final ValueNotifier<double>? homeOffset;

  static const double themeButtonSlot = 44;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: widget.homeOffset?.value ?? 0,
  );
  bool _applyingExternal = false;

  @override
  void initState() {
    super.initState();
    widget.homeOffset?.addListener(_applyExternalOffset);
    _scroll.addListener(_reportOffset);
  }

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.homeOffset != widget.homeOffset) {
      oldWidget.homeOffset?.removeListener(_applyExternalOffset);
      widget.homeOffset?.addListener(_applyExternalOffset);
    }
  }

  void _reportOffset() {
    if (_applyingExternal || widget.homeOffset == null) return;
    final double value = _scroll.offset;
    if ((widget.homeOffset!.value - value).abs() > 0.5) {
      widget.homeOffset!.value = value;
    }
  }

  void _applyExternalOffset() {
    final ValueNotifier<double>? source = widget.homeOffset;
    if (source == null || !mounted || !_scroll.hasClients) return;
    final ScrollPosition position = _scroll.position;
    if (!position.hasContentDimensions) return;
    final double target = source.value
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    if ((position.pixels - target).abs() < 0.5) return;
    _applyingExternal = true;
    _scroll.jumpTo(target);
    _applyingExternal = false;
  }

  @override
  void dispose() {
    widget.homeOffset?.removeListener(_applyExternalOffset);
    _scroll.removeListener(_reportOffset);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SizedBox(
              height: 52,
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '寻烬工具箱',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey<String>('home_search'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        settings: const RouteSettings(name: '/search'),
                        builder: (_) => const SearchPage(),
                      ),
                    ),
                    tooltip: '搜索',
                    icon: Icon(
                      Icons.search_rounded,
                      size: 21,
                      color: palette.textSecondary,
                    ),
                    constraints: const BoxConstraints.tightFor(
                      width: 40,
                      height: 40,
                    ),
                    padding: EdgeInsets.zero,
                  ),
                  const SizedBox(
                    width: HomePage.themeButtonSlot,
                    height: HomePage.themeButtonSlot,
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              key: const ValueKey<String>('home_scroll'),
              controller: _scroll,
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                    child: _PrimaryEntryCard(
                      key: const ValueKey<String>('home_primary_cognition'),
                      palette: palette,
                      icon: Icons.account_tree_rounded,
                      title: '认知树',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          settings: const RouteSettings(name: '/cognition'),
                          builder: (_) => const CognitionTreePage(),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '记录与回看',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        _AllRecordsButton(
                          key: const ValueKey<String>('home_all_records'),
                          palette: palette,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              settings: const RouteSettings(
                                name: '/all-records',
                              ),
                              builder: (_) => const AllRecordsPage(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Column(
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _QuickEntryCard(
                                key: const ValueKey<String>('home_ledger'),
                                palette: palette,
                                icon: Icons.receipt_long_rounded,
                                title: '记账',
                                onTap: () => LedgerRouter.open(context),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _QuickEntryCard(
                                key: const ValueKey<String>('home_checkin'),
                                palette: palette,
                                icon: Icons.task_alt_rounded,
                                title: '打卡',
                                onTap: () => CheckInRouter.open(context),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _QuickEntryCard(
                                key: const ValueKey<String>('home_focus'),
                                palette: palette,
                                icon: Icons.timer_rounded,
                                title: '专注',
                                onTap: () => FocusRouter.open(context),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _QuickEntryCard(
                                key: const ValueKey<String>('home_memo'),
                                palette: palette,
                                icon: Icons.edit_note_rounded,
                                title: '便签',
                                onTap: () => MemoRouter.open(context),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 96),
            child: _ToolsBar(
              key: const ValueKey<String>('home_tools'),
              palette: palette,
              onCalc: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  settings: const RouteSettings(name: '/calc'),
                  builder: (_) => const CalcHubPage(),
                ),
              ),
              onVault: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  settings: const RouteSettings(name: '/vault'),
                  builder: (_) => const VaultPage(),
                ),
              ),
              onHash: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  settings: const RouteSettings(name: '/hash'),
                  builder: (_) => const HashPage(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolsBar extends StatelessWidget {
  const _ToolsBar({
    super.key,
    required this.palette,
    required this.onCalc,
    required this.onVault,
    required this.onHash,
  });

  final AppPalette palette;
  final VoidCallback onCalc;
  final VoidCallback onVault;
  final VoidCallback onHash;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Divider(
          height: 1,
          indent: 16,
          endIndent: 16,
          color: palette.cardStroke,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Wrap(
            spacing: 18,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                '工具',
                style: TextStyle(fontSize: 12, color: palette.textTertiary),
              ),
              _ToolLink(
                key: const ValueKey<String>('home_tool_calc'),
                palette: palette,
                icon: Icons.calculate_rounded,
                title: '计算器',
                onTap: onCalc,
              ),
              _ToolLink(
                key: const ValueKey<String>('home_vault'),
                palette: palette,
                icon: Icons.password_rounded,
                title: '密码保险箱',
                onTap: onVault,
              ),
              _ToolLink(
                key: const ValueKey<String>('home_hash'),
                palette: palette,
                icon: Icons.tag_rounded,
                title: '哈希计算',
                onTap: onHash,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PrimaryEntryCard extends StatelessWidget {
  const _PrimaryEntryCard({
    super.key,
    required this.palette,
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final AppPalette palette;
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: palette.brandBlue.withValues(alpha: 0.24),
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: palette.brandBlue.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 26, color: palette.brandBlueDark),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: palette.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AllRecordsButton extends StatelessWidget {
  const _AllRecordsButton({
    super.key,
    required this.palette,
    required this.onTap,
  });

  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: palette.textSecondary,
        minimumSize: const Size(0, 32),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            '全部记录',
            style: TextStyle(fontSize: 12, color: palette.textSecondary),
          ),
          const SizedBox(width: 2),
          Icon(
            Icons.chevron_right_rounded,
            size: 16,
            color: palette.textTertiary,
          ),
        ],
      ),
    );
  }
}

class _QuickEntryCard extends StatelessWidget {
  const _QuickEntryCard({
    super.key,
    required this.palette,
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final AppPalette palette;
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 76,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.cardStroke),
          ),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 22, color: palette.brandBlueDark),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolLink extends StatelessWidget {
  const _ToolLink({
    super.key,
    required this.palette,
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final AppPalette palette;
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 17, color: palette.textTertiary),
              const SizedBox(width: 5),
              Text(
                title,
                style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
