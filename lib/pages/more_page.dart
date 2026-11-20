import 'package:flutter/material.dart';

import '../i18n/app_language.dart';
import '../i18n/tr.dart';
import '../theme/app_theme.dart';
import '../widgets/module_ui.dart';
import 'module_catalog.dart';
import 'quick_access_store.dart';

/// 全量模块页：默认按「日常 / 工具」分组，顶部带当前快捷栏预览和编辑入口。
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final QuickAccessStore quick = QuickAccessStore.instance;

    return Scaffold(
      key: const ValueKey<String>('more_page'),
      backgroundColor: palette.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ModuleTopBar(
              title: tr(context, '更多'),
              actions: <Widget>[
                IconButton(
                  key: const ValueKey<String>('more_edit_quick'),
                  onPressed: () => _openQuickEditor(context),
                  tooltip: tr(context, '编辑快捷栏'),
                  icon: Icon(
                    Icons.tune_rounded,
                    size: 21,
                    color: palette.textSecondary,
                  ),
                  constraints: const BoxConstraints.tightFor(
                    width: 44,
                    height: 44,
                  ),
                  padding: EdgeInsets.zero,
                ),
              ],
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: quick,
                builder: (BuildContext context, _) {
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    children: <Widget>[
                      _QuickPreview(palette: palette, quick: quick),
                      const SizedBox(height: 22),
                      _SectionTitle(palette: palette, title: tr(context, '日常')),
                      const SizedBox(height: 10),
                      _ModuleGrid(
                        keyName: 'more_daily_grid',
                        palette: palette,
                        modules: modulesInGroup(ModuleGroup.daily),
                      ),
                      const SizedBox(height: 22),
                      _SectionTitle(palette: palette, title: tr(context, '工具')),
                      const SizedBox(height: 10),
                      _ModuleGrid(
                        keyName: 'more_tools_grid',
                        palette: palette,
                        modules: modulesInGroup(ModuleGroup.tools),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openQuickEditor(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _QuickAccessSheet(),
    );
  }
}

class _QuickPreview extends StatelessWidget {
  const _QuickPreview({required this.palette, required this.quick});

  final AppPalette palette;
  final QuickAccessStore quick;

  @override
  Widget build(BuildContext context) {
    final List<AppModule> modules = <AppModule>[
      for (final String key in quick.keys)
        if (moduleByKey(key) case final AppModule module) module,
    ];

    return Column(
      key: const ValueKey<String>('more_quick_preview'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              tr(context, '快捷栏'),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${quick.keys.length}/${QuickAccessStore.maxKeys}',
              style: TextStyle(fontSize: 11, color: palette.textTertiary),
            ),
            const Spacer(),
            TextButton(
              key: const ValueKey<String>('more_edit_quick_text'),
              onPressed: () => _open(context),
              style: TextButton.styleFrom(
                foregroundColor: palette.brandBlueDark,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                tr(context, '编辑'),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (modules.isEmpty)
          Container(
            key: const ValueKey<String>('more_quick_preview_empty'),
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.surfaceContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              tr(context, '快捷栏为空，点「编辑」添加'),
              style: TextStyle(fontSize: 12, color: palette.textTertiary),
            ),
          )
        else
          Row(
            children: <Widget>[
              for (int i = 0; i < modules.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    key: ValueKey<String>(
                      'more_quick_${modules[i].keyName}',
                    ),
                    height: 64,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surfaceContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            modules[i].icon,
                            size: 18,
                            color: palette.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tr(context, modules[i].shortLabel),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            color: palette.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
      ],
    );
  }

  void _open(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _QuickAccessSheet(),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.palette, required this.title});

  final AppPalette palette;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: palette.textPrimary,
      ),
    );
  }
}

class _ModuleGrid extends StatelessWidget {
  const _ModuleGrid({
    required this.keyName,
    required this.palette,
    required this.modules,
  });

  final String keyName;
  final AppPalette palette;
  final List<AppModule> modules;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      key: ValueKey<String>(keyName),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisExtent: 88,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: modules.length,
      itemBuilder: (BuildContext context, int index) {
        final AppModule module = modules[index];
        return Material(
          color: palette.surfaceContainer,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey<String>('more_module_${module.keyName}'),
            onTap: () => module.open(context),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      module.icon,
                      size: 18,
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    tr(context, module.title),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.15,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _QuickAccessSheet extends StatelessWidget {
  const _QuickAccessSheet();

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final QuickAccessStore quick = QuickAccessStore.instance;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.82,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: quick,
          builder: (BuildContext context, _) {
            final List<AppModule> current = <AppModule>[
              for (final String key in quick.keys)
                if (moduleByKey(key) case final AppModule module) module,
            ];
            final List<AppModule> available = kAppModules
                .where((AppModule module) => !quick.contains(module.keyName))
                .toList();

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              tr(context, '快捷栏'),
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              LanguageStore.instance.isEnglish
                                  ? 'Up to ${QuickAccessStore.maxKeys}, pinned ones stay'
                                  : '最多 ${QuickAccessStore.maxKeys} 个；固定项不会被移除',
                              style: TextStyle(
                                fontSize: 11,
                                color: palette.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        key: const ValueKey<String>('quick_sheet_close'),
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: palette.textSecondary,
                        ),
                        constraints: const BoxConstraints.tightFor(
                          width: 44,
                          height: 44,
                        ),
                        padding: EdgeInsets.zero,
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    children: <Widget>[
                      ReorderableListView.builder(
                        key: const ValueKey<String>('quick_reorder'),
                        buildDefaultDragHandles: false,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: current.length,
                        onReorderItem: quick.reorderAdjusted,
                        itemBuilder: (BuildContext context, int index) {
                          final AppModule module = current[index];
                          final bool pinned = quick.isPinned(module.keyName);
                          return Container(
                            key: ValueKey<String>(
                              'quick_row_${module.keyName}',
                            ),
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: palette.surfaceContainer,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: <Widget>[
                                ReorderableDragStartListener(
                                  index: index,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: Icon(
                                      Icons.drag_handle_rounded,
                                      size: 20,
                                      color: palette.textTertiary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  module.icon,
                                  size: 20,
                                  color: palette.textSecondary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    tr(context, module.title),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  key: ValueKey<String>(
                                    'quick_pin_${module.keyName}',
                                  ),
                                  onPressed: () =>
                                      quick.togglePin(module.keyName),
                                  tooltip: pinned ? tr(context, '取消固定') : tr(context, '固定'),
                                  icon: Icon(
                                    pinned
                                        ? Icons.push_pin_rounded
                                        : Icons.push_pin_outlined,
                                    size: 19,
                                    color: pinned
                                        ? palette.brandBlueDark
                                        : palette.textTertiary,
                                  ),
                                  constraints: const BoxConstraints.tightFor(
                                    width: 40,
                                    height: 40,
                                  ),
                                  padding: EdgeInsets.zero,
                                ),
                                IconButton(
                                  key: ValueKey<String>(
                                    'quick_remove_${module.keyName}',
                                  ),
                                  onPressed: pinned
                                      ? null
                                      : () => quick.remove(module.keyName),
                                  tooltip: tr(context, '移出快捷栏'),
                                  icon: Icon(
                                    Icons.remove_circle_outline_rounded,
                                    size: 18,
                                    color: pinned
                                        ? palette.textTertiary.withValues(
                                            alpha: 0.35,
                                          )
                                        : palette.textTertiary,
                                  ),
                                  constraints: const BoxConstraints.tightFor(
                                    width: 40,
                                    height: 40,
                                  ),
                                  padding: EdgeInsets.zero,
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          Text(
                            tr(context, '添加模块'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            quick.isFull
                                ? (LanguageStore.instance.isEnglish
                                    ? 'All ${QuickAccessStore.maxKeys} slots used'
                                    : '已满 ${QuickAccessStore.maxKeys} 个')
                                : tr(context, '按优先级从高到低拖'),
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.textTertiary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (final AppModule module in available)
                        ListTile(
                          key: ValueKey<String>('quick_add_${module.keyName}'),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                          ),
                          dense: true,
                          leading: Icon(
                            module.icon,
                            size: 20,
                            color: palette.textSecondary,
                          ),
                          title: Text(
                            tr(context, module.title),
                            style: TextStyle(
                              fontSize: 13,
                              color: palette.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            module.group == ModuleGroup.daily ? tr(context, '日常') : tr(context, '工具'),
                            style: TextStyle(
                              fontSize: 10.5,
                              color: palette.textTertiary,
                            ),
                          ),
                          trailing: IconButton(
                            onPressed: quick.isFull
                                ? null
                                : () => quick.add(module.keyName),
                            tooltip: tr(context, '添加到快捷栏'),
                            icon: Icon(
                              Icons.add_circle_outline_rounded,
                              size: 19,
                              color: quick.isFull
                                  ? palette.textTertiary.withValues(alpha: 0.35)
                                  : palette.brandBlueDark,
                            ),
                            constraints: const BoxConstraints.tightFor(
                              width: 40,
                              height: 40,
                            ),
                            padding: EdgeInsets.zero,
                          ),
                        ),
                      if (available.isEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                          child: Text(
                            tr(context, '所有模块都已经在快捷栏里。'),
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.textTertiary,
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          key: const ValueKey<String>('quick_reset'),
                          onPressed: quick.reset,
                          style: TextButton.styleFrom(
                            foregroundColor: palette.textSecondary,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 36),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            tr(context, '恢复默认'),
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
