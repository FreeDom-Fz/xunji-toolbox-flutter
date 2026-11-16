import 'package:flutter/material.dart';

import '../calc/pages/calc_hub_page.dart';
import '../checkin/checkin_router.dart';
import '../countdown/countdown_router.dart';
import '../fit/fit_router.dart';
import '../focus/focus_router.dart';
import '../ledger/ledger_router.dart';
import '../memo/memo_router.dart';
import '../mistake/mistake_router.dart';
import '../pages/cognition_tree_page.dart';
import '../pages/file_detail_page.dart';
import '../pages/folder_detail_page.dart';
import '../theme/app_theme.dart';
import '../widgets/module_ui.dart';
import '../widgets/simple_sheet.dart';
import '../work/work_router.dart';
import 'search_models.dart';
import 'search_service.dart';

/// 全局搜索页：各模块的标题与正文一处可查，点结果看详情、再跳去对应模块
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _controller = TextEditingController();

  List<SearchDoc> _docs = const <SearchDoc>[];
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<SearchDoc> docs = await SearchService.collect();
    if (!mounted) return;
    setState(() {
      _docs = docs;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<SearchDoc> get _results => _query.trim().isEmpty ? const <SearchDoc>[] : SearchService.search(_docs, _query);

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final List<SearchDoc> results = _results;

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            const ModuleTopBar(title: '全局搜索'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  color: palette.searchBarBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.cardStroke),
                ),
                child: Row(
                  children: <Widget>[
                    const SizedBox(width: 12),
                    Icon(Icons.search_rounded, size: 18, color: palette.textTertiary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const ValueKey<String>('global_search_input'),
                        controller: _controller,
                        autofocus: true,
                        textInputAction: TextInputAction.search,
                        style: TextStyle(fontSize: 14, color: palette.textPrimary),
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: '搜便签、笔记、账单、记录…',
                          hintStyle: TextStyle(fontSize: 14, color: palette.textTertiary),
                        ),
                        onChanged: (String v) => setState(() => _query = v),
                      ),
                    ),
                    if (_query.isNotEmpty)
                      IconButton(
                        key: const ValueKey<String>('global_search_clear'),
                        onPressed: () {
                          _controller.clear();
                          setState(() => _query = '');
                        },
                        icon: Icon(Icons.close_rounded, size: 18, color: palette.textTertiary),
                        constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                        padding: EdgeInsets.zero,
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _query.trim().isEmpty
                  ? _IdleView(total: _docs.length, docs: _docs)
                  : results.isEmpty
                  ? _EmptyView(query: _query)
                  : _ResultList(results: results, query: _query),
            ),
          ],
        ),
      ),
    );
  }
}

class _IdleView extends StatelessWidget {
  const _IdleView({required this.total, required this.docs});

  final int total;
  final List<SearchDoc> docs;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final Map<SearchModule, int> counts = <SearchModule, int>{};
    for (final SearchDoc d in docs) {
      counts[d.module] = (counts[d.module] ?? 0) + 1;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      children: <Widget>[
        Text('已索引 $total 条', style: TextStyle(fontSize: 12, color: palette.textTertiary)),
        const SizedBox(height: 10),
        ModuleCard(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final SearchModule m in SearchModule.values)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: palette.surfaceContainer,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: palette.cardStroke),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(m.icon, size: 14, color: palette.brandBlueDark),
                      const SizedBox(width: 6),
                      Text(
                        '${m.label} ${counts[m] ?? 0}',
                        style: TextStyle(fontSize: 12, color: palette.textSecondary),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text('可以搜：笔记、便签、账单、专注、班次、训练、打卡、纪念日', style: TextStyle(fontSize: 12, height: 1.6, color: palette.textTertiary)),
      ],
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 0, 32, 80),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.search_off_rounded, size: 40, color: palette.textTertiary.withValues(alpha: 0.6)),
            const SizedBox(height: 12),
            Text(
              '没有找到「${query.trim()}」',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: palette.textPrimary),
            ),
            const SizedBox(height: 6),
            Text(
              '试试少一个字，或者搜商户名、科目、动作名',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: palette.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultList extends StatelessWidget {
  const _ResultList({required this.results, required this.query});

  final List<SearchDoc> results;
  final String query;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final int shown = results.length > 120 ? 120 : results.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            results.length > shown ? '找到 ${results.length} 条，先显示前 $shown 条' : '找到 ${results.length} 条',
            style: TextStyle(fontSize: 12, color: palette.textTertiary),
          ),
        ),
        ModuleCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: <Widget>[
              for (int i = 0; i < shown; i++) ...<Widget>[
                if (i > 0) Divider(height: 1, thickness: 1, indent: 52, endIndent: 14, color: palette.cardStroke),
                _HitRow(doc: results[i], query: query),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _HitRow extends StatelessWidget {
  const _HitRow({required this.doc, required this.query});

  final SearchDoc doc;
  final String query;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = paletteOf(context);
    final String preview = doc.body.trim();

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () => showHitSheet(context, doc),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: palette.iconTileBg, borderRadius: BorderRadius.circular(9)),
                child: Icon(doc.module.icon, size: 17, color: palette.brandBlueDark),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            doc.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: palette.textPrimary),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(doc.module.label, style: TextStyle(fontSize: 10, color: palette.textTertiary)),
                      ],
                    ),
                    if (preview.isNotEmpty && preview != doc.title)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          preview.replaceAll('\n', ' '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, height: 1.4, color: palette.textSecondary),
                        ),
                      ),
                    if (doc.meta.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          doc.meta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: palette.textTertiary),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right, size: 16, color: palette.textTertiary),
            ],
          ),
        ),
      ),
    );
  }
}

/// 从搜索结果跳到对应条目：有 id 的直达详情 / 详情面板，没 id 的才回落到模块首页
void openModule(BuildContext context, SearchModule module, {SearchDoc? doc}) {
  final String entryId = doc?.entryId ?? '';
  switch (module) {
    case SearchModule.cognition:
      if (entryId.isNotEmpty && doc!.parentId.isNotEmpty) {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => doc.entryKind == 'folder'
                ? FolderDetailPage(treeId: doc.parentId, folderId: entryId)
                : FileDetailPage(treeId: doc.parentId, nodeId: entryId),
          ),
        );
      } else {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: '/cognition'),
            builder: (_) => const CognitionTreePage(),
          ),
        );
      }
      break;
    case SearchModule.memo:
      entryId.isEmpty ? MemoRouter.open(context) : MemoRouter.openDetail(context, entryId);
      break;
    case SearchModule.ledger:
      entryId.isEmpty ? LedgerRouter.open(context) : LedgerRouter.openEntry(context, entryId);
      break;
    case SearchModule.focus:
      entryId.isEmpty ? FocusRouter.open(context) : FocusRouter.openEntry(context, entryId);
      break;
    case SearchModule.work:
      entryId.isEmpty ? WorkRouter.open(context) : WorkRouter.openEntry(context, entryId);
      break;
    case SearchModule.fit:
      entryId.isEmpty
          ? FitRouter.open(context)
          : FitRouter.openEntry(context, id: entryId, weight: doc?.entryKind != 'workout');
      break;
    case SearchModule.checkin:
      entryId.isEmpty ? CheckInRouter.open(context) : CheckInRouter.openDetail(context, entryId);
      break;
    case SearchModule.countdown:
      entryId.isEmpty ? CountdownRouter.open(context) : CountdownRouter.openDetail(context, entryId);
      break;
    case SearchModule.calc:
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: '/calc'),
          builder: (_) => const CalcHubPage(),
        ),
      );
      break;
    case SearchModule.mistake:
      entryId.isEmpty ? MistakeBookRouter.open(context) : MistakeBookRouter.openDetail(context, entryId);
      break;
  }
}

/// 结果详情：读全文 +（可选）跳去对应模块
Future<void> showHitSheet(BuildContext context, SearchDoc doc) async {
  final AppPalette palette = paletteOf(context);
  final String body = doc.plainDetail.trim();

  await showAppSheet<void>(
    context,
    title: doc.module.label,
    children: <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
        child: Text(
          doc.title,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: palette.textPrimary),
        ),
      ),
      if (doc.meta.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Text(doc.meta, style: TextStyle(fontSize: 12, color: palette.textTertiary)),
        ),
      if (body.isNotEmpty)
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: SizedBox(
              width: double.infinity,
              child: SelectableText(body, style: TextStyle(fontSize: 13, height: 1.6, color: palette.textPrimary)),
            ),
          ),
        ),
      const SizedBox(height: 12),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
        child: SizedBox(
          width: double.infinity,
          height: 46,
          child: FilledButton(
            key: const ValueKey<String>('search_open_module'),
            onPressed: () {
              Navigator.of(context).pop();
              openModule(context, doc.module, doc: doc);
            },
            child: Text(doc.entryId.isEmpty ? '打开${doc.module.label}' : '打开这一条'),
          ),
        ),
      ),
    ],
  );
}
