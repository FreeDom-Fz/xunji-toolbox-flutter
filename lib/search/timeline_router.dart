import 'dart:async';

import 'package:flutter/material.dart';

import '../calc/pages/calc_hub_page.dart';
import '../checkin/checkin_router.dart';
import '../checkin/pages/checkin_detail_page.dart';
import '../countdown/countdown_router.dart';
import '../fit/fit_router.dart';
import '../focus/focus_router.dart';
import '../ledger/ledger_router.dart';
import '../memo/memo_router.dart';
import '../mistake/mistake_router.dart';
import '../pages/cognition_tree_page.dart';
import '../pages/file_detail_page.dart';
import '../pages/folder_detail_page.dart';
import '../work/work_router.dart';
import 'search_models.dart';

/// 记录页时间线：点一行先出抽屉（读个大概），抽屉底部那个按钮才是真正的去向。
///
/// 各类型的口径：
/// - 随手记 / 待办：进便签首页，定位到这一条滚到屏幕中间并亮 1.5 秒；
/// - 日记：进便签首页，再压日记详情，返回一次落便签首页；
/// - 账单：进账单页，定位到这一笔滚到中间并亮 1.5 秒；
/// - 打卡：进打卡首页，再压打卡详情，返回一次落打卡首页；
/// - 专注：只进专注首页，不带这次记录的任何内容；
/// - 认知树文件：进这条记录所属的那棵树，再压文件编辑页——返回一次回那棵树，
///   再返回一次回软件主页（以前不管哪棵树都落默认树，第二棵树的笔记点开是空的）；
/// - 体重 / 训练：只进模块首页。
///
/// 「进模块首页再压详情」统一用连续两次 push 完成：差一次 await 就会卡在
/// 用户返回那一帧之后，详情也就永远压不上去了。
Future<void> openTimelineEntry(BuildContext context, SearchDoc doc) async {
  switch (doc.module) {
    case SearchModule.memo:
      if (doc.entryId.isEmpty) {
        await MemoRouter.open(context);
        return;
      }
      if (doc.entryKind == 'diary') {
        await MemoRouter.openDiaryFromList(context, doc.entryId);
        return;
      }
      await MemoRouter.open(context, focusId: doc.entryId);
      return;
    case SearchModule.ledger:
      if (doc.entryId.isEmpty) {
        await LedgerRouter.open(context);
        return;
      }
      await LedgerRouter.openFocus(context, doc.entryId);
      return;
    case SearchModule.checkin:
      _pushStacked(
        context,
        home: CheckInRouter.open,
        detail: doc.entryId.isEmpty
            ? null
            : (_) => CheckInDetailPage(habitId: doc.entryId),
        homeName: '/checkin',
      );
      return;
    case SearchModule.cognition:
      if (doc.entryId.isEmpty) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: '/cognition'),
            builder: (_) => CognitionTreePage(
              initialTreeId: doc.parentId.isEmpty ? null : doc.parentId,
            ),
          ),
        );
        return;
      }
      _pushStacked(
        context,
        homeName: '/cognition',
        children: <WidgetBuilder>[
          (_) => CognitionTreePage(
            initialTreeId: doc.parentId.isEmpty ? null : doc.parentId,
          ),
          (_) => doc.entryKind == 'folder'
              ? FolderDetailPage(treeId: doc.parentId, folderId: doc.entryId)
              : FileDetailPage(treeId: doc.parentId, nodeId: doc.entryId),
        ],
      );
      return;
    case SearchModule.focus:
      // 专注只跳首页：不把这次的科目、时长带进去
      await FocusRouter.open(context);
      return;
    case SearchModule.fit:
      await FitRouter.open(context);
      return;
    case SearchModule.work:
      // 时间线已不显示工时与工资，这里只是兜底
      await WorkRouter.open(context);
      return;
    case SearchModule.countdown:
      doc.entryId.isEmpty
          ? await CountdownRouter.open(context)
          : await CountdownRouter.openDetail(context, doc.entryId);
      return;
    case SearchModule.mistake:
      doc.entryId.isEmpty
          ? await MistakeBookRouter.open(context)
          : await MistakeBookRouter.openDetail(context, doc.entryId);
      return;
    case SearchModule.calc:
      // 计算器历史没有单条页面，只能落到计算器首页
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: '/calc'),
          builder: (_) => const CalcHubPage(),
        ),
      );
      return;
  }
}

/// 两层栈：模块首页 + 详情页，一次连续压进去。
///
/// 用 [children] 或 [home]/[detail] 两种写法都行：前者给认知树这种要自带
/// 首页构造的模块，后者给打卡这种首页要靠 router 先加载数据的模块。
void _pushStacked(
  BuildContext context, {
  required String homeName,
  List<WidgetBuilder>? children,
  Future<void> Function(BuildContext context)? home,
  WidgetBuilder? detail,
}) {
  if (children != null) {
    for (final WidgetBuilder builder in children) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          settings: RouteSettings(name: homeName),
          builder: builder,
        ),
      );
    }
    return;
  }
  if (home != null) {
    // 首页的 router 里要先把数据加载好再 push，但 push 本身不等返回
    unawaited(home(context));
    if (detail != null) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: detail));
    }
  }
}
