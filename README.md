# 寻烬工具箱（Flutter 版）

原生 Java 版的完整重写：同一套三 Tab 布局、轻底浮条底栏、主页置顶标题栏 + 圆形扩散换肤、认知树三层结构，改用 Flutter/Dart 实现。

## 下载

不想自己编译的话，直接装打包好的：**[Releases](https://github.com/FreeDom-Fz/xunji-toolbox-flutter/releases/latest)** 里的 `xunji-toolbox-1.1.4.apk`（74.6 MB，Android，允许「安装未知来源应用」即可）。

注意那是 **debug 签名**的包——`android/app/build.gradle.kts` 里 `signingConfig` 还是模板默认的 debug key。只适合自己装或给信任的人装，不能当防篡改的正式分发渠道。

## 版权与许可

本项目以 **GNU General Public License v3.0** 发布，全文见 [LICENSE](LICENSE)。

- **可以**：自由使用、修改、二次开发、分发，商业使用也不额外收费。
- **必须**：把改过的代码分发出去时，同样以 GPL v3 开放完整源代码，并保留原作者署名与许可声明；分发编译好的 APK 时，要一并提供取得对应源码的方式。
- **不允许**：改完之后闭源分发——包括打包上架、塞进闭源商业 App、或者只放出二进制不给源码。

关于约束边界，说清楚以免误解：GPL v3 管的是「分发」。自己在本机跑、团队内部自用、做成不对外发布的内部服务，都不触发开源义务。若希望连「改成网络服务给别人用」也一并约束，应改用 AGPL v3——本仓库目前没有采用。

## 导航

这是一个纯本地 Android 工具箱：十二个模块 + 「记录」时间线 + 全局搜索，数据只存在本机（`shared_preferences` 与 App 私有目录），不联网、不上传。下面三张表分别回答「App 里点哪里」「源码在哪」「文档读哪一节」。

### 应用导航

底栏三 Tab 是全部页面的起点：**主页 / 记录 / 我的**。模块本身都在前两个 Tab 的快捷入口和「更多」页里，任一模块最多两跳可达。

| 模块 | App 内入口 | 源码目录 |
| --- | --- | --- |
| 认知树 | 首页快捷栏「认知树」，或 更多 → 日常 | `lib/pages/cognition_tree_page.dart`、`lib/data/`、`lib/note/` |
| 记账 | 首页「记账」卡 / 快捷栏，或 更多 → 日常 | `lib/ledger/` |
| 打卡 | 首页「打卡」双卡 / 快捷栏，或 更多 → 日常 | `lib/checkin/` |
| 学习专注 | 首页「专注」卡 / 快捷栏，或 更多 → 日常 | `lib/focus/` |
| 极简便签 | 首页「便签」卡 / 快捷栏，或 更多 → 日常 | `lib/memo/` |
| 工时与工资 | 更多 → 日常 | `lib/work/` |
| 体重与训练 | 更多 → 日常 | `lib/fit/` |
| 错题本 | 更多 → 日常 | `lib/mistake/` |
| 倒计时与纪念日 | 更多 → 日常 | `lib/countdown/` |
| 计算器 | 更多 → 工具 | `lib/calc/` |
| 税务与利润 | 计算器 → 财税计算 | `lib/tax/` |
| 密码保险箱 | 更多 → 工具 | `lib/vault/` |
| 哈希计算 | 更多 → 工具 | `lib/hash_tool/` |
| 记录（时间线） | 底栏「记录」 | `lib/search/today_page.dart`、`lib/pages/all_records_page.dart` |
| 全局搜索 | 首页右上「搜索」 | `lib/search/` |
| 年度回顾 | 我的 → 名片卡背面 | `lib/review/` |
| 备份与迁移 | 我的 → 备份与迁移 | `lib/backup/` |
| 导出数据 | 我的 → 导出数据 | `lib/export/` |
| 应用权限 | 我的 → 权限管理 | `lib/pages/app_permissions_page.dart` |

首页快捷栏与「更多」页共用同一份模块目录 `lib/pages/module_catalog.dart`：快捷栏可拖排序、可增删，没放进快捷栏的模块在「更多」页按 日常 / 工具 两组列出，所以不存在「模块被藏起来、界面上点不到」的情况。

### 文档目录

| 主题 | 章节 |
| --- | --- |
| 跑起来 | [环境与参数](#sec-01)、[目录结构](#sec-02)、[编译与安装](#sec-32) |
| 全局外壳 | [iOS 化：转场 / 回弹 / 触觉 / 大标题](#sec-03)、[三个 Tab 与底栏](#sec-04)、[主页标题栏与圆形扩散换肤](#sec-05)、[「我的」页 · 主题配色板](#sec-06)、[全站配色](#sec-07) |
| 认知树与笔记 | [认知树三层结构](#sec-08)、[便签页](#sec-09)、[数据](#sec-10)、[导入 / 导出树](#sec-11) |
| 计算与财税 | [计算器](#sec-12)、[税务与利润计算](#sec-13) |
| 记账 | [记账](#sec-14)、[账单导入（微信支付 xlsx）](#sec-15) |
| 日常模块 | [倒计时与纪念日](#sec-16)、[极简便签](#sec-17)、[工时 / 专注 / 体重（build29）](#sec-18)、[专注后台计时（build31）](#sec-20)、[番茄休息段（build32）](#sec-21) |
| 记录与搜索 | [全局搜索 + 今日复盘（build33）](#sec-22)、[记录页点一条直达那一条](#sec-47) |
| 错题本 | [错题本（build34）](#sec-23) |
| 备份与导出 | [三模块备份 / 恢复（build30）](#sec-19)、[全量加密备份（build35）](#sec-24)、[备份保留与快照（build36）](#sec-25)、[备份管理收口（build37）](#sec-26)、[数据导出（build39）](#sec-27)、[备份格式 v2（build40）](#sec-28)、[大文件响应修复](#sec-29)、[分阶段进度](#sec-30) |
| 工程与验收 | [版本控制](#sec-31)、[验收状态](#sec-33)、[端上联调修掉的缺陷](#sec-34)、[已知差异与后续](#sec-68) |
| 迭代日志 | [1.1.0 起逐轮记录](#sec-35)（`sec-35` 到 `sec-67`，按版本从旧到新） |

`sec-35` 往后是按轮次写的实现日志：每一节都说清「这轮改了什么、为什么这么改、验证到哪一步」，查历史取舍和踩过的坑从那里翻。

<a id="sec-01"></a>
## 环境与参数

| 项目 | 值 |
| --- | --- |
| 框架 | Flutter 3.47.9（stable）/ Dart 3.13.7 |
| 版本 | `1.1.4+13`（自用试用版，记录页类型筛选 + 年度卡片成图 + 概览四格等高 + 「我的」页重做 + 顶部卡双面等高等、视觉收口 + 「关于」块与关于页 + GitHub 图标与官网端口 + 记录页换区间保留筛选 + 日记富文本编辑器） |
| 平台 | Android（本次只生成了 android 目录） |
| 包名 | `com.example.studyapp`（沿用原生版占位值） |
| 应用名 | 寻烬工具箱 |
| 依赖 | `shared_preferences`（持久化）/ `flutter_quill`（整篇富文本）/ `flutter_localizations`（全站中文，含选区工具条的折叠按钮） |
| 编译 SDK / 最低版本 | 跟随 Flutter 3.47 默认（compileSdk 36 / minSdk 21） |

测帧耗时/流畅度时，模拟器必须用硬件后端启动：`emulator.exe -avd Medium_Phone_API_37.0 -no-window -no-boot-anim -no-snapshot -gpu host`，启动后 `adb shell dumpsys SurfaceFlinger | Select-String "GLES:"` 应显示真实显卡（如 AMD Radeon 780M）；若显示 SwiftShader 说明仍是软件渲染，测出来的数值不代表代码性能。

<a id="sec-02"></a>
## 目录结构

```
lib/
├── main.dart                     # 启动：读主题偏好 + 初始化树仓库 → MaterialApp
├── theme/
│   ├── app_theme.dart            # AppPalette.fromSeed（种子色 → 整套角色色）、AppSeedColor 扩展、paletteOf、buildAppTheme
│   ├── theme_store.dart          # ThemeStore：外观档位 light/dark/system + 键 theme_mode
│   ├── seed_store.dart           # SeedStore：种子色 + 键 theme_seed
│   └── circle_reveal.dart        # 换肤参数 RevealSpec（900ms / 两条曲线 / 半径）+ CircleRevealClipper
├── widgets/
│   ├── theme_button.dart         # 44dp 圆按钮 + 日月 CustomPaint + 半圈纯旋转（无淡入淡出）
│   ├── app_tab_bar.dart          # 液态玻璃胶囊底栏（整项胶囊选中态 + 底部 SafeArea）
│   ├── simple_sheet.dart         # 底部弹层容器 + 分组标签 + 单行
│   ├── name_dialog.dart          # 命名输入弹框（全选 + 确定/取消）
│   ├── note_export_card.dart     # 分享用长图渲染（只读）
│   └── node_actions.dart         # 长按卡片操作层（重命名 / 删除 / 分享文件）
├── note/                         # 便签编辑区域（整篇富文本，六个文件各管一摊）
│   ├── note_styles.dart          # 样式表（16sp / 行高 1.65、标题字号、列表符号自绘）+ 缩进宽度
│   ├── note_editor.dart          # QuillEditor 组装：图片块、链接动作层、scrollController 透传、textScaler
│   ├── note_editor_controller.dart # 编辑状态中枢：doc/光标/局部样式/段落样式/撤销重做/落位/图片增删改
│   ├── note_toolbar.dart         # 键盘上方工具条（两排格式 + 图片/文字/撤销/重做/提示）
│   ├── note_image_embed.dart     # 本地图片块渲染（按 dpr 算 cacheWidth）
│   └── note_selection_menu.dart  # 中文选区菜单 + 网址相关项
├── data/
│   ├── tree_models.dart          # TreeNode / TreeItem（递归 JSON）
│   ├── tree_repository.dart      # TreeRepository：树与节点读写（SharedPreferences）
│   ├── tree_transfer.dart        # 单棵树的导出 / 导入（含图片内嵌、结构校验、id 重排）
│   ├── note_doc.dart             # 便签正文块模型 + 样式 + #xunji:doc:2: 编解码（落盘格式）
│   └── note_quill_bridge.dart    # NoteDoc ⇄ Quill Delta 双向转换 + 属性映射
├── services/                     # MethodChannel 封装：share / link / image / transfer
├── search/                       # build33 横切：全局搜索 + 今日复盘（只读各模块 store）
│   ├── search_models.dart        # SearchModule / SearchDoc / TodayEntry / TodaySnapshot
│   ├── search_service.dart       # 九个模块的索引收集、分词匹配、当天汇总与时间线
│   ├── search_page.dart          # 搜索页：输入即筛、结果详情弹层、打开对应模块
│   └── today_page.dart           # 今日复盘（「记录」Tab）：2×2 汇总 + 当天流水
├── mistake/                      # build34：错题本（模型 / 排期 / 存储 / 图片 / 五个页面）
│   ├── models/mistake_models.dart
│   ├── engine/mistake_engine.dart
│   ├── data/mistake_store.dart
│   ├── services/                 # 原生桥、提醒同步、图片占用与清理
│   ├── widgets/mistake_image.dart
│   ├── pages/                    # 首页 / 录入 / 裁剪 / 重做 / 统计
│   └── mistake_router.dart
├── backup/                       # build35–37：全量加密备份（容器 / 快照 / 留档 / 服务 / 页面）
│   ├── backup_crypto.dart        # PBKDF2-HMAC-SHA256 + AES-256-GCM，.xbk 文件格式
│   ├── backup_snapshot.dart      # 九模块白名单、zip 草稿、解包校验、计数
│   ├── backup_store.dart         # build37：本机留档、保留设置、单份锁定、总容量上限、全部清空
│   ├── backup_service.dart       # 采集 / 导出 / 留档 / 恢复前快照 / 覆盖恢复 / 回滚
│   └── backup_page.dart          # 「我的 → 备份与迁移」、本机备份列表、管理 / 保留设置 / 清空全部
├── tax/                          # 税务与利润模块（独立目录，现有功能只用到它的一个入口）
│   ├── rules/tax_rules.dart      # 政策常量（税率 / 起征点 / 累进表 / 减免系数 / 版本 / 免责）
│   ├── models/tax_models.dart    # 数字格式化、字段与结果模型、超额累进速算
│   ├── engine/tax_engine.dart    # 13 个纯函数计算（不碰 UI 与存储）
│   ├── data/calc_defs.dart       # 15 个计算器声明 + 4 个场景模板
│   ├── data/tax_store.dart       # 历史 / 收藏 / 账本 / 免责已读（SharedPreferences）
│   ├── data/tax_export.dart      # CSV 长表与纯文本导出
│   ├── pages/tax_page.dart       # 门户
│   ├── pages/tax_calc_page.dart  # 通用表单 + 顶部摘要条 + 明细弹层
│   ├── pages/tax_history_page.dart # 历史 / 账本 / 备注 / 导出
│   └── widgets/                  # 卡片、计算器行、数字输入框、结果卡
├── util/
│   └── note_meta.dart            # 时间格式化、字数统计、网址识别与选区命中
└── pages/
    ├── main_page.dart            # 三 Tab + 轻底浮条底栏 + 圆形扩散换肤（两套场景叠放）
    ├── home_page.dart            # 置顶标题栏（标题 + 搜索按钮 + 44dp 主题按钮位）+ 横向快捷栏 + 最近记录
    ├── mine_page.dart            # 我的：外观与主题配色板（种子色派生整页）
    ├── cognition_tree_page.dart  # 认知树主页：搜索 / 卡片流 / 功能选项 / 设置
    ├── folder_detail_page.dart   # 文件夹详情：子文件夹轮播 + 文件列表 + 空目录引导
    ├── note_share_preview_page.dart # 分享长图预览 + RepaintBoundary 取图 + 分享
    └── file_detail_page.dart     # 便签详情：chip / 标题 / 元信息 / 正文，点哪落哪 + 800ms 自动保存
```

<a id="sec-03"></a>
## iOS 化：转场 / 回弹 / 触觉 / 大标题

这四项改的是「手感」，不是配色，所以不动已经验收过的皮肤。

**页面转场**在 `lib/theme/app_theme.dart` 的 `pageTransitionsTheme` 里，六个平台全部映射到 `CupertinoPageTransitionsBuilder`：二级页从右侧压进来、旧页按 1/3 速度左移并压暗，是 iOS 的 push，而不是 Material 的纵向抬起 + 淡入。注意这个类在 `package:flutter/cupertino.dart` 里（`src/cupertino/route.dart`），material 不导出，必须 `import ... show CupertinoPageTransitionsBuilder` 才能用。

**滚动回弹**在 `lib/theme/app_scroll_behavior.dart`：`AppScrollBehavior extends MaterialScrollBehavior`，比默认实现多做两件事——`getScrollPhysics` 返回 `BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics())`，滚到边界还能拽出一段再弹回；`buildOverscrollIndicator` 直接返回 child，把 Android 那道蓝色辉光（Material 3 的边缘拉伸）关掉，iOS 语汇里没有这个东西。挂在 `MaterialApp.scrollBehavior` 上，全站一次生效。`AlwaysScrollable` 是有意的：iOS 里内容不满一屏的列表也能拉出橡皮筋。

**底栏吸附触觉**在 `app_tab_bar.dart` 的 `onHorizontalDragEnd`：松手落位那一刻给一次 `HapticFeedback.lightImpact()`。它比视觉更早告诉用户「这一格接住了」。

**大标题收缩**见下一节。

这三条都是纯配置，截图判断不了（模拟器的合成手势抓不到 700ms 内的中间帧），所以 `test/ios_feel_test.dart` 直接断言配置本身：转场 builder 是 `CupertinoPageTransitionsBuilder`、`ScrollConfiguration.of` 拿到的是 `AppScrollBehavior`、physics 是 `BouncingScrollPhysics` 且 parent 是 `AlwaysScrollableScrollPhysics`、首页最后一个纵向 `Scrollable` 用的确实是这套 physics。

等宽数字不用再补：`FontFeature.tabularFigures()` 已经在 `today_page`、`mine_page`、`home_panels`、`focus_page`、`year_card_page`、`loan_page` 六处用过（数一下得用全小写 `tabularFigures` 去搜，写 `TabularFigures` 会一条都搜不到）。

<a id="sec-04"></a>
## 三个 Tab 与底栏

`MainPage` 用 `IndexedStack` 撑住主页 / 记录 / 我的三页，底栏以 `Positioned` 叠在内容之上，首页底部按底栏高度和系统 inset 预留滚动空间。底栏高 64、左右外边距 19、32 圆角（等于条高一半，即胶囊），不画外投影——`ClipRRect` 本身会把外阴影裁掉，且液态玻璃靠自身细线与亮度差和内容分离，加投影反而显脏。`SafeArea(top:false)` 用 `minimum: EdgeInsets.only(bottom: 10)` 吃住底部手势区或三键导航。

几何按 iOS 26 浮动胶囊对过一遍：条高 64 对 62、左右 19 对 393pt 屏上 21 的折算值、底距约 24 对 22、胶囊圆角与选中态形态一致；字号 10、图标 23、字重统一 Medium（HIG 的标签栏口径：10pt Medium、方形 glyph 目标 23pt、常规图标视觉 25pt）。

玻璃本体在 `GlassSurface`：`ClipRRect` 裁圆角后叠两层滤镜——内层是原生 `BackdropFilter` 高斯（σ=3）把背后内容轻度化开，外层 `ImageFilter.shader` 跑 `shaders/liquid_glass.frag`。着色器按圆角 SDF 求边缘法线，走 v2 的窄带折射曲线 `k=(1-t^0.3)²`（band 24dp、位移 20 物理 px、色散 8 物理 px），折射位移与色散都乘 k 权重贴在边缘附近；色散是 R/G/B 三通道各自偏移后独立采样，不是把三张采样混一起。边缘画 1.5px 等距线（深色纯白 / 浅色中灰，因为浅色玻璃本身近白，描白线等于没画），深色另加 2.5px 顶边内高光。背景透出 43%（深色 28%），其余亮度由玻璃体色补足，透出前先把背景饱和度压到四成——这一档叫「清透型」：底下的文字和图标块能认出形状，但被整体压淡，不会压过标签本身。浅色这条档位是 0.43 而不是最初的 0.45：选中胶囊是白色 0.85、叠在栏体上已经顶到 253 的白色上限，0.45 档在背后是白卡时栏体也顶到 241，两者只差 12/255（4.7%），低于大色块上稳定的可分辨阈值，滚到纯白列表区域胶囊会整块融进栏体。0.43 把栏体拉到约 236（差 16/255），再配合指示器那道 0.8px 的极淡暗边（深色不加），选中态才在任何背景上都立得住——苹果在浅色下也是靠边缘定义而非加大亮度差，继续压暗栏体会把它变成一块灰板，清透取向就没了。σ 取 3 是有意的：σ2 时文字笔画还完整，会跟标签抢注意力；σ8 以上只剩均值，退化成一块磨砂板。着色器纹理坐标按 `u_size`（引擎填的整屏快照尺寸）归一化，玻璃矩形由 Dart 实测后经 `u_rect` 传入；磨砂不放进着色器——稀疏取样会把文字拉成多重残影。`ImageFilter.isShaderFilterSupported` 为假时自动退回「blur 18 + 半透明填充 + hairline 细边」，启动路径上不会崩。

选中胶囊是 Stack 里独立的一层指示器，不再由每个 item 各自带底色：宽度为项目宽 −8、高度为条高 −8（56）、圆角 28，颜色是**白色抬高**（浅色 0.85 / 深色 0.14）而不是品牌色染色——tint 只落在图标与文字上，用品牌蓝当底会把整条切成三块灰板。图标 23、文字 10 `w500`；颜色走 160ms 补间，图标形态本身硬切（outlined / filled 两套 `IconData` 无法插值）。

指示器可以横向拖动。标签高亮只由「胶囊有没有压到这一格的图标」决定，判定区是图标本体那 23dp 而不是整个格（格宽约 107dp，图标居中、离格边还有四十来 dp，按整格算会出现胶囊刚蹭到格边、离图标还很远就先亮了）；压在两个图标上时两个同时变亮，与页面停在哪一页无关（容差 0.5dp，避免贴边时在边界上闪）。判定用的位置不是胶囊的瞬时坐标：拖动时跟手指，其余时候取动画的目标位——`tapSpring` 的 ζ=0.62 对应 8.4% 过冲，滑到位后会往外多探约 9dp，按瞬时坐标判定会让隔壁标签在那一下闪亮。页面切换的时机分两种：**点按**是页面立刻切、胶囊随后用 `tapSpring`（k300 / ζ0.62，约 400ms，末尾带一点过冲）滑过去；**拖动**是胶囊跟着手走、页面一直停在旧页，松手后按胶囊中心就近吸附，用 `settleSpring`（k500 / ζ0.78，约 200ms，几乎不过冲）落定，落定那一刻才切页面；拖回原位则页面不动。弹簧用 `Ticker` + `SpringSimulation` 手动推进而不是 `AnimationController.animateWith`——后者会把过冲 clamp 到边界，「落得准」和「滑得有劲」就都出不来；自带 0.001px 的完成判定在这个尺度上永远等不到，所以按「位置误差 < 0.6px 或超过 1.5s」收尾。拖拽与列表纵向滚动不冲突：底栏是浮在内容之上的独立层级，手势在条内就被它接管。「记录」用 `history_rounded`，选中与未选中同图。`test/tab_bar_overshoot_test.dart` 锁住这两条边界：过冲不点亮第三格、胶囊跨过格边但没压到图标时那一格不亮。

<a id="sec-05"></a>
## 主页标题栏与圆形扩散换肤

主页顶部 52dp 标题栏不参与滚动：左边「寻烬工具箱」19sp 加粗（固定字号），右边 44dp 圆形主题按钮。

标题做过一版随滚动收缩（静止 26sp、滚过 60dp 收到 19sp），已按用户要求撤掉，原因记在这里免得以后再走一遍：26 是照 iOS Large Title 折出来的（34pt 配 52pt 栏高，按比例落到 52dp 栏），但 iOS 真正的大标题是「内容的一部分、滚动时往上移走，同时导航栏里 17pt 小标题淡入」——两个元素、两段动势。预算内只做到了「一个 Text 原地缩字号」，位置一动不动，出来的是被挤压感而不是被收进栏里，首屏标题也比原有验收过的观感重一截。要做对得把大标题拆进滚动内容、顶栏再叠一层做淡入，属 `Stack` 重构，不在这轮范围内。

按钮参数（按 Mobile UI Studio 那版规格）：

| | 圆底 | 图标 |
| --- | --- | --- |
| 浅色主题 | `#FFFFFF` | 蓝色月亮 `#4A7DFF` |
| 深色主题 | `#0F1319` | 金色太阳 `#FFB302` |

> 提示词里写的是「浅色态太阳 / 深色态月亮」，与你上一轮明确要求的「太阳对应深色主题、月亮对应浅色」相反。这里按你上一轮的口径实现；要换回提示词写法，把 `ThemeButton` 里 `dark` 与太阳/月亮的对应关系对调即可（一处）。

图标框 = 按钮直径 × 0.54；太阳中心圆 0.42×图标框 + 8 条 0.1×0.15 圆角射线；月亮是「实心圆 0.8 + 按钮底色圆 0.62 偏移 (+0.16, −0.12)」挖出的月牙。按压缩放 0.93 / 140ms `easeOutCubic`，热区等于按钮本身的 44×44。

**扩散怎么做的**（`MainPage` 里完成，`ClipPath` + `CustomClipper`）：

1. 同一份场景（三 Tab + 底栏）用两套配色各渲染一遍，上下叠放，布局逐像素一致；每层自带 `ColoredBox(color: palette.surface)` 底色，否则裁出来的圆里只有卡片换色、页底会透出下层旧配色。
2. 上层是目标配色，套 `ClipPath(clipper: CircleRevealClipper)`，每次只改半径 —— 布局不动、文字不缩放、不重新排版，变的只是可见区域。
3. **半径 = 按钮中心到页面四个角的最远距离 × 曲线进度**（`RevealSpec.reach` 取四角最大值），保证任何屏幕比例都能铺满。
4. 上层包 `IgnorePointer`，只展示不接事件；扩散期间底层再加一层全屏 `GestureDetector` 吞掉点击，避免中途切 Tab 或重复触发。
5. 主题按钮不放在任何一层里，而是 `Stack` 的最后一个子级，浮在裁剪层之上 —— 全程只有一个按钮，不会被裁掉。

**主题状态什么时候提交**：扩散铺满（控制器 `completed`）那一帧才 `ThemeStore.setDark(target)`，紧接着 `_reveal.reset()` 把上层撤掉。两件事同帧，此时上层正好盖满整屏、底层已是新配色，看不出切换。`MaterialApp` 设了 `themeAnimationDuration: Duration.zero`，提交是瞬时的，铺满后不会再多一段 200ms 的补渐变。

**图标旋转怎么和状态同步**：扩散和旋转共用同一个 `AnimationController`（900ms），只是各套各的曲线 —— 扩散 `Cubic(0.4,0,0.2,1)`，旋转 `Cubic(0.22,1,0.36,1)`（`RevealSpec.iconCurve`）。所以两者必然同一帧起跑、同一帧收尾，不存在“等铺满才转”。控制器给出 0→1 的进度，映射成 0→180°（`math.pi * progress`，注意 `Transform.rotate` 吃的是弧度，写 0.5 只会转 90°）。按钮底色与日月归属在点击瞬间切到目标态（`_iconDarkOverride`），跟主题提交是两套状态。

**纯旋转，没有淡入淡出**：不要用两个 `Opacity` 做交叉 —— 那样中途必然同时看到太阳和月亮。改为任何一帧只构建一个图元：`showMoon = progress >= 0.5`，条件插入只留其一（`if (!showMoon)` 太阳、`if (showMoon)` 月亮），月亮在内层预先倒转 180°，图层转到 180° 时正好正立。切换点选在 90°（图标侧立、太阳八向对称，硬切看不出来），于是全程既没有两个图标同框，也没有两个都很淡的空白段。测试逐帧断言两个 Key 的 `evaluate().length` 之和恒为 1，并断言按钮子树里没有任何 `Opacity`。

**连点为什么不会重复扩散**：`MainPage` 的 `_revealing` 闸门从点击起锁到 `completed`，期间点击直接丢弃。因为不再截图，连点的代价只是白跑一次动画，不会叠层。

**扩散“卡卡的”到底是什么（实测记录）**

`adb shell dumpsys gfxinfo com.example.studyapp` 对 Flutter 无效：返回 `Total frames rendered: 0`，因为 Flutter 自绘走自己的渲染引擎，不经 HWUI 统计。有效手段是在 `main()` 里临时挂一个逐帧探针（已删除，勿留）：

```dart
SchedulerBinding.instance.addTimingsCallback((List<FrameTiming> ts) {
  for (final t in ts) {
    print('FT span=${t.totalSpan.inMilliseconds} '
        'build=${t.buildDuration.inMilliseconds} '
        'raster=${t.rasterDuration.inMilliseconds}');
  }
});
```

同一操作（点主题按钮，900ms 扩散 + 180° 旋转）在两种渲染后端下的实测：

| 渲染后端 | build | raster | 单帧 span | 体感帧率 |
| --- | --- | --- | --- | --- |
| 模拟器 SwiftShader 软件渲染（`-gpu swiftshader_indirect`） | 0–19ms | **30–110ms** | 55–184ms | 约 15–25fps |
| 模拟器硬件 GPU（`-gpu host`，AMD Radeon 780M / GLES 3.1） | 1–9ms | **1–2ms** | 4–14ms | 满 60fps |

60fps 的单帧预算只有 16.6ms，所以结论分两层：

1. **Dart 侧不是瓶颈**：build 最坏 19ms 且多数 < 10ms；瓶颈在 raster（`BackdropFilter(sigma: 20)` 的全屏模糊、两层全屏离屏合成、`ClipPath` 离屏层，在 CPU 软件光栅化下极贵）。换到硬件 GPU 后 raster 直接掉到 1–2ms，动画在代码层面是满帧的。
2. **观感上“顿”来自曲线而不只是帧率**：旋转用 `Cubic(0.22, 1, 0.36, 1)`，在 900ms 里按时间百分比取样得到进度 —— 10% 时已转 40%、20% 时 67%、30% 时 83%、50% 时 96%、70% 时 99.4%，也就是**前 180ms 干完八成角度，后面 600 多毫秒几乎静止**，看起来像“冲一下然后卡住”。扩散用的 `Cubic(0.4, 0, 0.2, 1)` 分布正常（10%→2.6%、30%→37%、50%→78%、70%→94%），所以扩散本身不顿，顿的是图标那半。

因此判据是：**先用硬件 GPU 复测再决定要不要动代码**。若在弱 GPU 真机上仍掉帧，才考虑结构性优化（场景只构建一次、扩散只更新裁剪层、玻璃栏模糊降级），不要凭“感觉卡”直接改实现。

**已落地的结构优化（视觉零变化）**：`MainPage.build` 里原先在 `AnimatedBuilder` 内部调用两次 `_scene()`，等于每帧重建两棵完整场景（两个 `Theme` + `Scaffold` + `IndexedStack`，其中 `MinePage` 每帧都要 build 并重跑 `ColorScheme.fromSeed`）。现在：

1. 两套场景的 Widget 按「种子色 | 亮度 | 当前 Tab」缓存成同一实例，重复 build 时 Flutter 直接跳过整棵子树的重建；
2. 目标层用 `Offstage` 常驻（Element 已建好、布局过，只是不绘制），点按钮那一帧不再新建一棵完整场景；
3. 扩散层 `AnimatedBuilder(child: targetScene)` 只重算裁剪半径，按钮单独一个 `AnimatedBuilder` 只重绘按钮自己。

**A/B 结论（很重要，别再往这个方向猜）**：把裁剪层里的子内容换成**一个纯色 `ColoredBox`**，逐帧 `build` 仍是 5–8ms —— 说明这部分开销不在“面板重建”，而在**每一帧重新生成并合成一个整屏的圆形裁剪层**（`ClipPath` + 全屏 layer 掩膜）。所以：

- 想更快，只能改动画手法本身（例如先把目标场景渲染成一张图，扩散期间只做贴图裁剪），而不是继续优化 widget 树；
- 在 120/144Hz 屏上每帧预算只有 8.3/6.9ms，这套“逐帧全屏圆形裁剪”在 60Hz 上够用、在高刷上就是“略卡但不至于很卡”，属于方案的固有成本；
- 已试过但无收益的两项：扩散期间关掉目标层玻璃栏模糊（`build` 不降、底栏观感变亮变实，已回退）、`ClipPath` 改 `Clip.hardEdge`（软渲染 raster 100ms→109ms，无改善，已回退）。


<a id="sec-06"></a>
## 「我的」页 · 主题配色板

「我的」Tab 是一个设置页风格的配色板：既能切浅色/深色/跟随系统，也能点一颗种子色让整页配色同时换掉。

**取色链路**（这是这套组件的核心）：

1. `SeedStore` 只存一个值 —— 种子色。6 颗候选：蓝色 `#4a6cf7`（默认）、绿色 `#2f855a`、橙色 `#c4622d`、紫色 `#7c5cd6`、青色 `#12868c`、粉色 `#c8497e`。
2. `ColorScheme.fromSeed(seedColor:, brightness:)` 把它展开成整套 Material 3 角色色（Flutter 端走 HCT，自带对比度保证；Web/RN 端用「种子 → HSL → 按角色分配 tone」近似同一套角色名）。
3. 组件里**不出现任何写死的颜色**，只引用角色名：`surface` / `surfaceContainer` / `surfaceContainerHigh` / `onSurface` / `onSurfaceVariant` / `outline` / `primary` / `onPrimary` / `primaryContainer`。

所以换种子只换一套 token，卡片底色、分隔线、开关轨道、主按钮、彩色小标题全部同时变 —— 不是只换按钮颜色。

**深浅是同一颗种子的两端**：同一色相、只换 tone（`brightness`），没有单独的深色配色表。

**版式**（360×800 下按提示词逐项实现）：标题「我的工作台」→ 彩色小标题「外观与主题」（`primary`、12sp、w600）→ 大卡（`surfaceContainer`、圆角 18、内边距 12、内部间距 12）：三档分段控件（轨道 `surfaceContainerHigh` + `outline` 描边 + 圆角 13 + 内边距 4；每档高 38 胶囊，选中换 `surface` 底 + `outline` 描边 + 轻投影 + `onSurface` w700）→ 1px `outline` 分隔线 → 「选择你喜欢的主题色」+「点一下，整页跟着换」→ 6 颗色点（直径 42、两端对齐、下方带名称）→ 第二张卡「通知与同步」3 行（行内边距 11、行间 1px `outline`；首行开关开：轨 `primary`、滑块 `onPrimary`；其余关：轨 `surfaceContainerHigh`、`outline` 描边、滑块 `onSurfaceVariant`）→ 底部主按钮（`primary` / `onPrimary`、圆角 14、高 46）+ 10.5sp `onSurfaceVariant` 说明；卡片间距 12。

**色点不是纯色圆**：上半 50% 是种子色本身、下半 50% 是这颗种子派生出的浅色 `primaryContainer`，两半之间是硬边（画两段矩形再 `ClipOval`，不是渐变）。外描边 1px `outline`；选中时外面加 2px `primary` 亮环、环与圆点之间留 1px 空隙，中间叠白色对勾；按下整颗缩到 0.94；默认选第一颗。

**动效**：换色/换档统一 320ms —— `AnimatedTheme` 包住整页，`ColorScheme` 在这里被逐色插值；选中环、对勾、圆点描边、开关轨道都走 `AnimatedContainer` / `AnimatedOpacity` 同一个 320ms，不会硬切。

**「系统默认」是真的跟随系统**：`ThemeMode.system` 时用 `MediaQuery.platformBrightnessOf(context)` 解出当前亮度，系统切深浅页面自己跟着变，不用再点一次。

**持久化**：外观档位写 `flutter.theme_mode`（`light` / `dark` / `system`），种子色写 `flutter.theme_seed`（ARGB 整型）。启动时 `ThemeStore.load()` + `SeedStore.load()` 各自读回，两处都是 `SharedPreferences`。

> 与换肤动画并存的做法：`MaterialApp` 的 `themeAnimationDuration` 仍是 `Duration.zero`（保证主页圆形扩散铺满那一刻是瞬切），320ms 的渐变只由「我的」页自己那层 `AnimatedTheme` 提供，互不影响。

**已知边界**：种子色现在驱动整站（见下一节），「我的」页只是把这条链路暴露给用户看的一层界面。

<a id="sec-07"></a>
## 全站配色：一颗种子驱动整站

整站取色只有一条链路，页面里不写死颜色：

```
SeedStore.seed  ─┐
                 ├─→ ColorScheme.fromSeed(seedColor:, brightness:) ─→ AppPalette.fromSeed() ─→ 组件
ThemeStore.mode ─┘        （HCT，自带对比度保证）
```

- `AppSeedColor`（`ThemeExtension`）挂在 `ThemeData` 上，`paletteOf(context)` 从主题里取种子 + 亮度，再用 `AppPalette.fromSeed()` 换算出整套 palette。主页、认知树、文件夹页、便签页、弹窗、底部弹层、底栏全都走这一个入口，所以换种子是整站换色。
- 用扩展而不是全局单例，是为了让「我的」页那层 `AnimatedTheme` 把种子一起插值：切色时颜色渐变过去，不是硬切。
- `AppPalette.fromSeed` 的角色映射：强调色 = 种子本身（`brandBlue`），`brandBlueDark`/选中态激活色 = 同色相提亮或压暗；表面、卡片、描边、搜索栏、弹层底色 = `surface` / `surfaceContainer` / `outlineVariant` / `surfaceContainerHigh` / `surfaceContainerLow`；文字 = `onSurface` / `onSurfaceVariant` / `outline`；危险色 = `error`；图标块底色 = 种子 14%（深色档 20%）压到表面上。
- 底栏不再固定蓝：填充色从 `surfaceContainer` 派生，选中图标底色与选中文字取种子色相，细边保持中性。
- 种子色只有 6 颗，蓝色用的是原生版一直沿用的品牌蓝 `#1E88E5`；提示词里那颗 `#4A6CF7` 偏靛紫，落到整站强调色上会改变既有观感，所以初始默认仍保持原来的蓝。已经存过 `#4A6CF7` 的旧数据在 `SeedStore.load()` 里一次性迁移成 `#1E88E5`。
- 持久化仍是两个键：`flutter.theme_mode`（`light`/`dark`/`system`）+ `flutter.theme_seed`（ARGB 整型）。
- 回归断言：`test/mine_page_test.dart` 里「换种子色整站跟着换」把种子切绿后，逐个检查 `HomePage` 的 `colorScheme.primary`、`AppTabBar.palette.brandBlue`、`CognitionTreePage` 的 `colorScheme.primary` 都变成了绿。


<a id="sec-08"></a>
## 认知树三层结构

三个页面都不显示底部 Tab 栏（独立 `Navigator` 路由压栈）。

### 第一层：认知树主页

- 顶栏：左返回箭头（48dp 热区 / 22dp 图标，纯图标无文字），右侧依次是树名、⋯（功能选项）、⚙（设置）；
- 搜索栏只在当前树内按标题模糊匹配，结果同样以卡片列出（含深层节点），搜不到给空态；
- 内容区为纵向卡片流：左图标方块 + 标题，右侧创建时间 `MM-dd HH:mm`，圆角 16、1dp 描边；文件夹图标 / 便签图标按类型区分；
- 右下角「＋ 新建」`FloatingActionButton.extended`，弹层两项：新建文件夹 / 新建文件（纯文本便签）；
- 功能选项弹层：创建自定义树（创建后自动切换）、切换已创建的树（勾选当前）；
- 设置弹层：默认进入的树（可改）、重命名当前树、删除当前树（二次确认；删到一棵不剩会自动重建一棵内置树）。弹层不带标题和分组小标题，三行之间用 1dp 细分隔线；
- **长按任意文件夹 / 便签卡片**（主页、搜索结果、文件夹页里的子文件夹和文件都有）弹出操作层：重命名、删除；便签在「删除」下面还多一行**分享文件**，直接把「标题 + 空行 + 正文」交给系统分享面板（正文为空的便签只分享标题，分享完不改动原文件）。分享不引第三方包：`lib/services/share_service.dart` 走 MethodChannel `com.example.studyapp/share`，由 `MainActivity.kt` 构造 `ACTION_SEND` + `text/plain` 再套 `Intent.createChooser`；通道不可用时提示「当前设备没有可用的分享面板」，不静默失败。文件夹没有正文，因此不显示这一行。删除要二次确认，文件夹会提示里面有多少个节点一起删。长按的震动和弹层时机分开：长按到时间只震一下，等手指抬起才弹层，否则弹层会在抬手那一下被遮罩当成点击关掉。

### 第二层：文件夹详情

- 顶栏：返回箭头 / 当前文件夹名 / 房子图标（`popUntil` 路由名为 `/cognition`，一次清掉整叠文件夹页回到认知树主页）；
- 上半「子文件夹」横向轮播，每张 144dp 宽小卡（图标方块 + 名称 + 创建时间）；下半「文件」沿用主页卡片样式；
- **同层顺序固定「文件夹在上、文件在下」**：`TreeRepository.addNode` 新建节点时按类型插位——文件夹插到自己那一段的末尾、文件永远追加到最末，所以不会出现「建了文件夹 → 建了文件 → 又建文件夹」之后文件被夹在中间。渲染侧还有一层兜底（`cognition_tree_page._foldersFirst` 与 `mind_map_view._foldersFirst`）：历史遗留的交错数据在列表视图和脑图里同样按「文件夹组 → 文件组、组内保持原序」展示。
- **文件队列支持长按拖动排序**：按住一行先震动，拖起来后这一行脱队跟手（放大 1.02、投影加深、描边染种颜色），并且被拖的那行排在 Stack 末位，始终压在其他行上面画；其余行按当前插入位置让出空位，再用各自的弹簧动画（`Cubic(0.18,1.16,0.32,1.0)`，280ms）滑到新槽位。插入位置每帧按手指中心重算，手指停在半路其它行也停在半路；松手后按 `Curves.easeOutCubic`（200ms）平滑归位，不做回弹，然后写回 `TreeNode` 顺序。长按但没拖动、直接抬手仍是重命名 / 删除弹层。文件行固定 74dp（60 卡片 + 10 行距），让位按整数槽位算；拖到屏幕上下边缘时外层滚动会跟着走。
- 空目录首次进入自动弹一次引导（新建文件夹 / 新建文件 / 以后再说），不反复打断；
- 右下角同样有「＋ 新建」，非空目录也能随时加节点；**脑图模式下这个「＋ 新建」也在**，可以直接在当前层建文件夹或便签，建完画布即时出现新节点。

### 第三层：便签详情
- 顶栏：返回箭头 / 删除（二次确认，删完回上一层）；
- 上方单行标题输入（19sp 加粗、无下划线），1dp 分隔线后是多行正文，占满剩余空间可滚动；
- 自动保存：`PopScope` 返回时写回，`didChangeAppLifecycleState` 退到后台也写回，`dispose` 兜底；标题留空落成「未命名」。

### 第四层：思维导图视图（列表 / 脑图双视图）

- 入口：认知树主页顶栏最右（⋯ ⚙ 之后）一个纯图标按钮，文件夹页顶栏房子图标左侧同样有一个；图标 `hub_outlined` = 脑图模式，切过去后变 `view_list_rounded` = 目录模式，再点回来。tooltip 走「脑图模式 / 目录模式」，顶栏不带文字。
- 同一份 `TreeNode` 数据两套渲染，不改数据结构：根节点 = 当前树名（主页）或当前文件夹名（文件夹页）；文件夹是可折叠父节点，文件是叶子。
- 交互按「主体去下一层 / 箭头管折叠」拆开：点文件夹（或根节点）卡片**主体**是进到那一层（文件夹页），从脑图点进去会保持脑图态（`initialMindmap`）；只有点卡片右侧的**箭头热区**才展开 / 收起这一支，收起时箭头处显示剩余子节点数（如 `2 >`）。点文件叶子直接打开便签内容页。
- 布局是自研的分层树：`_measure` 先算每棵子树占多高，`_place` 让父节点竖直居中于子树、子节点上下排列；节点 132×42dp、层间 36dp、行间 10dp。
- 连线用 `CustomPainter` 画三次贝塞尔（左右各一半控制点），末端加点；颜色取种子色的 `brandBlue` 半透明，自动跟随配色板换色。
- 画布外面套 `InteractiveViewer`：`boundaryMargin: EdgeInsets.all(double.infinity)` 让画面像 Obsidian 关系图谱那样无限自由拖动（拖到边缘不回弹），缩放范围 0.3–3.5。
- `_fit` 只在每个视口尺寸生效一次（只记 `_lastViewport`）：进入时把整张图缩进屏宽并居中（下限 0.5），之后拖动、展开、收起都不抢镜头。
- 脑图模式下认知树主页隐藏搜索栏与「新建」FAB；文件夹页保留「＋ 新建」（可以在脑图里直接加节点）。空树给「还没有任何节点」引导。从脑图点进空文件夹不弹「这里还是空的」，切回目录模式时才补弹一次。返回箭头、页面栈、便签保存逻辑都沿用原来的。


<a id="sec-09"></a>
## 便签页（对齐红米笔记）

- 置顶栏 56dp，取 `palette.surface` 底色；置顶栏下沿与标题下方都不再画分界线（滚动细线已删，标题下也没有 1px 分隔，正文前只留 10dp 间距）。
- 内容自上而下：所属文件夹 chip（`folderLabelOf` 取父文件夹标题，根层回落树名；`iconTileBg` 打底 + `brandBlueDark` 图标与文字，圆角 16）→ 标题输入框 → `上次编辑 11月12日 上午10:09 ｜ 118字` → 正文。
- 进页面时列表已经先往上顶了 chip 的整段高度（`_chipBlock = 54`），所以 chip 默认藏在置顶栏后面；手指往下拖才露出来（下面留 10dp），往上滑又缩回去。内容比一屏短也拖得动：滚动内容用 `ConstrainedBox(minHeight: 视口高 + _chipBlock)` 撑出可滚动余量。松手时若正卡在「露一半」，会往最近的一头补 180ms 收尾，不会停在半截。
- 字数不计空白（`countNoteChars`），输入即时刷新；`updatedAt` 只在标题/正文真的变化时才写 now，打开看一眼不会改「上次编辑」。图片块不计入字数。
- **正文是整篇富文本编辑器**（`lib/note/`，flutter_quill 11.6）：整篇只有一个编辑实例，所以能跨段落拖选，再一次性把 H1/H2/H3、粗体/斜体/下划线/删除线、引用、列表、对齐、文字颜色套到多段——这是方案 A 的核心收益。旧的「一段一个 TextField」实现（`note_editor.dart` / `note_text_controller.dart` / `note_editor_test.dart`）与随后那版 `lib/widgets/note_quill_editor.dart` + `lib/widgets/note_toolbar.dart` 都已删除：Flutter 的选区活不出一个 `TextField`，跨段框选在那套结构里做不到。
- **编辑区域的文件分工**（`lib/note/`，页面只碰这六个）：`note_styles.dart` 样式表与列表符号；`note_editor.dart` 组装 `QuillEditor`（图片块、链接动作层、`scrollController` 透传、把 `MediaQuery.textScalerOf` 传给符号构建器）；`note_editor_controller.dart` 是状态中枢（`ChangeNotifier`：doc / 控制器 / 焦点 / 撤销重做 / 光标落位 / 图片增删改）；`note_toolbar.dart` 工具条；`note_image_embed.dart` 图片块渲染；`note_selection_menu.dart` 中文选区菜单。`file_detail_page.dart` 只剩页面骨架（顶栏、chip、标题、字数、分享/删除、保存链路）。
- **存储格式一字未改**：落盘仍是 `NoteDoc`（前缀 `#xunji:doc:2:` + 块 JSON，段落样式键 `h/a/l/i/q`、字符样式 `r:[[起,长,flags,颜色]`）。进编辑器时 `note_quill_bridge.dart` 把 NoteDoc 换成 Quill Delta，退出/自动保存时再换回来；图片是自定义 embed（类型 `note_image`，值存本地绝对路径），转回 `t:'i'` 图片块。所以老便签零迁移，分享长图、字数统计（`toPlainText`，图片不计字数）口径也照旧。
- **逐段排版**：段落样式 H1/H2/H3、引用、无序/有序列表、缩进 0–3、左/中/右对齐；字符级样式粗体/斜体/下划线/删除线/文字颜色。行高与段间距都在 `note_styles.dart` 里用 `DefaultStyles` 覆盖（正文 16sp / 行高 1.65，标题 22·19·17sp）。
- **键盘上方工具条**（`NoteToolbar`）：只在软键盘弹起（`viewInsets.bottom > 0`）时贴在键盘上沿。底排常显「图片 / 文字 / 撤销 / 重做 /（再点「文字」收起的提示）」；点「文字」展开上面两排格式：第一排 H1 H2 H3、B I U S、引用，第二排 无序/有序、左/中/右对齐、文字颜色、清除。**「减少缩进 / 增加缩进」两颗按钮已删**（用户问「这两个到底干嘛的」、且删掉后 360dp 宽两排才刚好放得下、右侧不再被裁）；缩进仍生效，只是入口收进列表层级里（`noteListIndentWidth(26 + indent*16)`），以后要露出来再加。颜色点展开成第三排色点（红橙黄绿蓝紫粉灰 + 恢复默认）。每颗按钮都包 `Semantics(button: true, label: …)`，两排外层各套 `FittedBox(scaleDown)` 兜底。
- **点哪落哪**：整页 `Stack` 底下垫一层 `GestureDetector(behavior: opaque)`，点正文之外任意空白就进编辑，并把屏幕坐标交给 `focusAt(Offset globalPosition)`（`renderEditor.getPositionForOffset` → `updateSelection`），光标落在手指正下方那一行；点在最后一行下面则夹到文末。标题回车（`textInputAction: next`）直接跳正文。
- **自动保存**：输入停手 800ms 落盘（`_autosaveDelay`），`_save()` 用 `_saving/_saveAgain` 串行化避免并发写；`PopScope` / 生命周期 `paused|inactive` / `dispose` 三处兜底。<br>内容长了能滚、滚时有滚动条（`Scrollbar(controller: _scroll, thickness: 2, interactive: false)`）；页面自己的滚动器还透传给 `QuillEditor(scrollController:)`，这样光标被键盘挡住时由 quill 自己把光标滚进可视区（含 `scrollBottomInset`），不用手算。
- **图片插入**：相册走 `ACTION_GET_CONTENT`（`image/*`），拍照走 `MediaStore.ACTION_IMAGE_CAPTURE` + `FileProvider` 写到 `filesDir/note_images/`；两条路都把结果复制进私有目录，只存绝对路径。图片在正文里占一整行；点击全屏预览（`InteractiveViewer` 0.8–4 倍），长按弹「查看大图 / 替换图片 / 删除图片」。
- **中文选区菜单**：整篇编辑器挂自定义 `contextMenuBuilder`，`AdaptiveTextSelectionToolbar` 出「剪切 / 复制 / 粘贴 / 全选」；选区里含网址时最前面多两项「跳转浏览器 / 复制链接」。全站没有英文菜单项：`MaterialApp` 挂了 `flutter_localizations` + `locale: zh_CN`，装不下的项折叠成「⋮」图标（未挂 delegate 前那个折叠位会显示英文 `More`）。
- **链接**：点正文里的链接只落光标，不跳浏览器（`onLaunchUrl` 故意留空实现）；只有选区菜单里的「跳转浏览器」或长按链接后的动作层才拉起浏览器。长按链接弹自己的中文动作层「跳转浏览器 / 复制链接」，由 `linkActionPickerDelegate` 接管 flutter_quill 的默认弹层——那个默认弹层要读 Quill 自带的多语言表，本工程没装，会抛异常、弹出一片空白。长按未被链接覆盖的文字仍是上面那套选区菜单。
- 网址识别走 ASCII 白名单正则（`note_meta.dart`），遇中文、全角括号、空白即截断：`https://www.uotan.cn(关于root)` 只取到 `https://www.uotan.cn`；选区与网址的判断走 `urlInRange()`（选区区间与网址区间有交集就算命中）。
- **分享**：置顶栏的分享图标弹「分享笔记」两选一。以文字形式分享 = 标题 + 空行 + `NoteDoc.toPlainText()`（图片和样式剥掉，只发文字）；以图片形式分享 = 进预览页（`NoteSharePreviewPage`），页面用 `NoteExportCard` 把整篇渲染成一张长图（标题、时间字数、逐段样式、图片块都在），点「分享图片」时从 `RepaintBoundary` 取 3 倍 PNG，经 `com.example.studyapp/share` 的 `shareImage` 落到 `cacheDir/images/`，再由 `FileProvider` 生成 `content://` 交 `ACTION_SEND image/png`。
- 自动保存保留：`dispose` / `PopScope` / 生命周期 `paused|inactive` 都会存一次（存前先 `syncFromControllers()` 把 Quill 文档写回 `NoteDoc`），`_deleted` 防止删完再存。
<a id="sec-10"></a>
## 数据

- `TreeRepository` 把整棵树序列化成嵌套 JSON 存进 `SharedPreferences`：
  - 键 `trees`：`[{id, name, builtin, createdAt, nodes:[{id, type, title, content, created, updated, children}]}]`
  - 键 `default_tree_id`：默认进入的树
- 节点类型只有 `folder` / `file`；`TreeNode` 提供 `count` / `collectMatches` / `find` / `containerOf` / `parentOf` / `formatTime`；
- 新建节点校验空名与同层重名（不同层可同名）；内置树可改名、可删除。

**注意**：Flutter 的 `shared_preferences` 落在 `FlutterSharedPreferences.xml`，原生版在 `cognition_trees.xml`，两套数据不互通。本轮不迁移旧数据，首次启动会重建一棵空的内置「认知树」。

<a id="sec-11"></a>
## 导入 / 导出树

入口都在认知树主页的 ⋯「功能选项」里：导出这棵树 / 导入树文件。一次只搬**当前这一棵树**，不碰别的树。

**文件格式**（`lib/data/tree_transfer.dart`）：

```json
{
  "schema": "xunji-tree",
  "version": 2,
  "app": "寻烬工具箱",
  "exportedAt": "2026-11-12T10:14:45.561822",
  "tree": { "id": "...", "name": "传输验证", "createdAt": 1794478301746,
            "nodes": [ { "id": "...", "type": "folder|file", "title": "...",
                         "content": "...", "created": ..., "updated": ...,
                         "children": [ ... ] } ] }
}
```

- `tree` 内部与 `SharedPreferences` 里存的完全同构，所以导出/导入是对同一份数据的搬家，不是另一套模型；`JsonEncoder.withIndent('  ')` 出人读格式。
- 导入认得三种输入：带描述头（标准）、顶层裸树对象（有 `nodes`）、顶层裸节点数组；节点 `type` 只收 `folder`/`file`（`dir` 当 folder，其余当 file），`title` 兼容 `name`、`content` 兼容 `body`/`text`，时间缺省给 now。
- `version` 比当前新就提示先升级，`schema` 不是 `xunji-tree` 直接报「不是本应用导出的树文件」；导入还有上限：200 层、2 万节点。
- 导入时**树 id 与节点 id 全部重新生成**，所以同一个文件导入两次是两棵独立的树，不会覆盖原来那棵；树名撞了就自动加后缀「（导入）」「（导入 2）」，然后切到新树并提示「已导入「X」：a 个文件夹 · b 个便签」。

**图片怎么跟着走**（这是这套东西唯一的难点：便签里的图存的是本机私有目录的**绝对路径**，换台设备必然失效）：

- 导出：问一句「带图片一起走 / 只导文字」。选带图时按 `#xunji:doc:2:` 的块 JSON 做加减——只把图片块 `{"t":"i","p":path}` 换成 `{"t":"i","d":base64,"m":"image/png"}`（去掉 `p`），段落、样式、其余字段一个字节都不碰；读图用 `dart:io` 直接读绝对路径（同一个沙箱，不需要新插件）。不压缩（纯 Dart 只能出 PNG，出不了 JPEG），改为报「共 N 张图（X MB）」并设 25MB 上限，超限就让用户改选只导文字。
- 导入：`d` 解码后逐张写回 `filesDir/note_images/import_<ts>_<size>.<ext>`（原生 `saveImage` 复用 `imagesDir()`），再把 `p` 换成新路径、去掉 `d`/`m`——**落盘格式因此与平时编辑的便签完全一致**，不需要任何迁移。
- 选只导文字时直接原样保留 `content` 字符串（连图片路径都不动），文件小一个数量级；单张图救不回来只丢那一张，不让整篇便签跟着废掉。

**原生侧**（`MainActivity.kt` + `file_paths.xml`）：

| 通道 | 方法 | 作用 |
| --- | --- | --- |
| `.../transfer` | `cacheDir` | 返回 `cacheDir` 绝对路径，导出文件落在 `cache/exports/寻烬-树名-20261112-1014.json` |
| `.../transfer` | `shareFile` | FileProvider 取 `content://` → `ACTION_SEND` + `ClipData` → 系统分享面板（可存到「文件」、发微信/邮件） |
| `.../transfer` | `pickFile` | `ACTION_OPEN_DOCUMENT`（`*/*` + `CATEGORY_OPENABLE`，requestCode **2003**），`ContentResolver` 按 UTF-8 读回 `{name, content}`，上限 32MB，取消回 null |
| `.../transfer` | `saveImage` | 导入时把内嵌图字节写进 `note_images/`，返回绝对路径 |

`file_paths.xml` 为此新增 `<cache-path name="cache_exports" path="exports/"/>`（原有的 `note_images/` 与 `cache/images/` 不变）。

<a id="sec-12"></a>
## 计算器

主页第二张卡是「计算器」（副标题「财税 · 贷款 · 换算 · 比价」，路由 `/calc`），点进去是分组入口页 `lib/calc/pages/calc_hub_page.dart`：财税计算（进原来的税务与利润页）、贷款计算、工资到手、人民币大写、折扣比价、存款 / 理财利息、单位换算、日期计算，共八个入口。税务模块整体套壳进计算器，页面本身没拆改。

```
lib/calc/
├── engine/
│   ├── loan_engine.dart      # 等额本息 / 等额本金、逐期表、提前还款两策略、手续费折年化
│   ├── salary_engine.dart    # 五险一金拆分、累计预扣推到第 N 月、年终奖两法对比、单位成本
│   ├── rmb_upper.dart        # 数字 ⇄ 中文大写（到千万亿级、角分整、负数、按分四舍五入）
│   ├── discount_engine.dart  # 直接折扣 / 满减 / 第二件半价 / 多件折扣 + 单位价对比
│   ├── interest_engine.dart  # 单利 / 年复利 / 月复利 / 日复利、到期本息、等效年化
│   ├── unit_engine.dart      # 七类单位倍率表 + 温度仿射换算、单值换算与全单位对照
│   └── date_engine.dart      # 日期解析、相差天数、加减天/月/年、工作日、加工作日
└── pages/
    ├── calc_hub_page.dart    # 计算器首页（八个分组入口）
    ├── loan_page.dart        # 房贷 / 车贷：三档预设、还款方式、提前还款、还款明细表
    ├── salary_page.dart      # 工资到手：月薪 + 基数 + 四项个人比例 + 专项附加 + 月份 + 年终奖
    ├── rmb_upper_page.dart   # 人民币大写：数字→大写 / 大写→数字 双模式，复制结果
    ├── discount_page.dart    # 折扣与比价：算优惠 / 比单位价 两模式
    ├── interest_page.dart    # 存款 / 理财利息：计息方式、本金利率期限、常见期限、到期本息
    ├── unit_page.dart        # 单位换算：七类切换、从/到单位下拉、交换、全单位对照表
    └── date_page.dart        # 日期计算：相差几天 / 推算日期 / 工作日 三模式
```

计算器的接入方式分两种：财税那 14 个走 `CalculatorDef` 声明式框架（自动获得历史、收藏、明细与算式）；贷款、工资到手、大写、折扣、利息、单位、日期各自建页（贷款要逐月明细表和提前还款双情景，工资到手要拆五险一金并显示单位成本，大写输出是文本且要反向解析，折扣要并排展示两种规格的单价，单位换算要下拉选单位与全单位对照，日期要三种模式与日期文本输出），不写历史与收藏。

**贷款口径**：月供按「本金 × 月利率 × (1+月利率)^期数 ÷ ((1+月利率)^期数 − 1)」算，最后一期吸收浮点误差；等额本金首月最高、逐月递减；提前还款分「缩短期限、月供不变」与「月供降低、期限不变」，一次性结清按剩余本金计。手续费折年化用「月手续费 ÷ 贷款金额 × 12」，只作为参考，不并入月供。

**大写口径**：整数到「元」写「整」；有角无分写「X元X角整」；有分不写「整」；角为 0 补「零」；上限约 1000 万亿，超过提示；小数按分四舍五入。反向解析接受「人民币 / 圆 / 正 / 整」等常见写法，也接受纯阿拉伯数字，非法写法给具体原因。

**工资到手口径**：五险个人部分 = 社保基数 × 养老/医疗/失业比例（默认 8 / 2 / 0.5%），公积金个人 = 公积金基数 × 比例（默认 7%），三者基数分开填；个税按累计预扣预缴，把同样的月薪重复到「本年度第 N 月」，本月税 = 累计应纳税额 − 前 N−1 月累计税额，所以第 12 个月通常比第 1 个月扣得多；单位成本 = 税前 + 社保基数 × 单位五险合计比例（默认 24.7%）+ 公积金基数 × 单位公积金比例（默认 7%），仅作参考。年终奖对比按「这份月薪发满 12 个月」估算全年：单独计税用奖金 ÷ 12 查月表再回乘全额，并入则算全年税额增量，自动选出更省的一种。各地费率与上下限不同，页面所有比例都可改。

**折扣口径**：按单笔订单、同款商品算，不叠加优惠券、不跨店、不含平台补贴；第二件半价按「两件 1.5 件价」折算，奇数件最后一件按原价；单位价按商品标注净含量算，赠品不计入规格，每克单价小于 1 元时按四位小数展示。

**存款利息口径**：一次性存入、到期一次性还本付息，不含定投、利息税、申赎费、管理费。单利 = 本金 × (1 + 年利率 × 年数)；按年复利 = 本金 × (1 + 年利率)^年数；按月复利 = 本金 × (1 + 年利率/12)^(年数×12)；按日复利 = 本金 × (1 + 年利率/365)^(年数×365)。等效年化 = (本息 ÷ 本金)^(1 ÷ 年数) − 1，用来把单利、复利拉到一个口径上比较。期限不满一年填小数（8 个月约 0.67）。

**单位换算口径**：长度 / 面积 / 重量 / 体积 / 速度 / 存储用「倍率到基准单位」换算（1 斤 = 0.5 千克、1 亩 = 666.67 平方米、1 英里 = 1.609344 千米、1 GB = 1024 MB）；温度是仿射换算（摄氏 / 华氏 / 开尔文，公式换而不是乘倍率）。切换种类时从/到单位重置为该类前两个，数值保留，可直接「交换单位」。

**日期计算口径**：解析容忍 `2026-11-13`、`2026/11/13`、`2026.11.13`、`20261113`，范围 1900–2200，非法日期（如 2 月 30 日）返回空并提示。相差天数默认不含首尾（1 号到 3 号 = 2 天），打开开关后含首尾（= 3 天）。推算日期支持按天 / 按月 / 按年，正数往后负数往前，按月遇月底钳制到当月最后一天（1 月 31 日 + 1 月 = 2 月 28 日）。工作日只跳过周六周日，不认法定节假日与调休。

<a id="sec-13"></a>
## 税务与利润计算

计算器首页的「财税计算」入口进的就是这一页；三个 Tab、玻璃底栏、便签、树结构一行都没动（外部代码只改了 `home_page.dart`：把 `_EntryCard` 参数化，再加第二张卡，后改为「计算器」并改路由 `/calc`）。

代码全部落在 `lib/tax/`：

```
lib/tax/
├── rules/tax_rules.dart      # 政策常量总表（税率、起征点、累进表、减免系数、政策版本、免责声明）
├── models/tax_models.dart    # Fmt 数字格式化 + 字段/结果模型 + 超额累进速算
├── engine/tax_engine.dart    # 纯函数计算引擎（不碰 UI、不读写存储）
├── data/
│   ├── calc_defs.dart        # 15 个计算器的声明表（字段、显隐条件、提示）+ 4 个场景模板
│   ├── tax_store.dart        # 历史记录 / 收藏 / 账本 / 免责已读（SharedPreferences）
│   └── tax_export.dart       # CSV（长表）与纯文本导出，走 transfer 通道的 cacheDir + shareFile
├── pages/
│   ├── tax_page.dart         # 门户：旗舰卡 / 常用 / 场景模板 / 三个分组 / 最近记录 / 页脚口径
│   ├── tax_calc_page.dart    # 通用表单：改动即重算、顶部摘要条 + 明细层、退页自动存历史
│   └── tax_history_page.dart # 历史：按账本筛选、备注、回填、分享单条、导出、清空
└── widgets/
    ├── tax_widgets.dart      # 图标映射、卡片、分组标题、计算器行、数字输入框、时间格式
    └── tax_result_card.dart  # 结果卡：大号数字 + 明细 + 可展开算式 + 政策提示 + 警示
```

**15 个计算器**（`kCalculators`）：

| 分组 | 计算器 | 关键口径 |
| --- | --- | --- |
| 旗舰 | 综合税费 | 增值税 + 附加 + 所得税联动，一路算到净利润、净利率、综合税负率 |
| 税种 | 增值税 | 一般纳税人 13/9/6/0 销项 - 进项（留抵结转）；小规模 1%/3%/5% + 月 10 万 / 季 30 万起征点 + 专票不免 |
| 税种 | 附加税费 | 城建 7/5/1% + 教育 3% + 地方教育 2%，六税两费减半开关 |
| 税种 | 企业所得税 | 小微实际 5% / 一般 25% / 高新 15%，含纳税调整与弥补亏损，超 300 万给警示 |
| 税种 | 经营所得个税 | 五级 5–35% 速算，年减除业主费用 6 万开关 |
| 税种 | 工资个税（按月） | 累计预扣预缴：本月应扣 = 累计应纳税额 - 已预缴，顺带算本月到手；「截至上月累计所得 / 已预缴」不填即按单月算（视作年度第一个月） |
| 税种 | 工资个税（全年） | 七级累进 + 6 万基本减除 + 六项专项附加；年终奖单独 vs 合并自动比选并给出差额 |
| 税种 | 劳务报酬 | 每次 4000 以内减 800、超过减 20%，20/30/40% 预扣，按年次数汇总 |
| 税种 | 印花税 | 11 个税目 + 证券交易 1‰（不参与减半），减半开关 |
| 利润 | 利润测算 | 变动/固定成本拆分 → 毛利、毛利率、营业利润、净利润、净利率、单位售价/单位变动成本/单位净利 |
| 利润 | 盈亏平衡 | 保本销量 / 保本营收 / 安全边际率 / 预计利润；单位边际贡献 ≤ 0 时直接判不可行 |
| 利润 | 双方案对比 | 两组定价·成本·销量·综合税负率，比净利与差额，指出更优方案 |
| 反向 | 倒推营收 | 目标净利 → 所需营收 |
| 反向 | 倒推报价 | 目标到手 → 不含税报价 / 含税开票额（把增值税、附加、所得税一起反解） |
| 反向 | 倒推进项 | 目标增值税税负率 → 需要的进项税与含税采购额 |

**4 个场景模板**（`kPresets`）：个体户/线下小店（小规模 1% + 经营所得）、电商卖家（佣金/快递/推广进变动成本）、小微企业（一般纳税人 13% + 小微 5%）、自由职业者（劳务报酬预扣）。点模板即带值打开对应计算器，并在底部提示一句该场景的注意点。

**交互设计**：

- 改动即重算，没有「计算」按钮；顶部一条固定摘要（结果标题 + 大号数字 + 复制 + 明细入口），输入时始终能看到结果在变；点「明细」出弹层，里面是完整结果卡：逐行明细（可展开全部）、逐条算式（可展开核对）、政策提示、显著警示。
- 单选字段带显隐条件：小规模才出现「征收率 / 专票销售额」，一般纳税人才出现「进项税率 / 含税进项」，切一下就变表单。
- 历史：退页自动存（有输入才存），也可在明细层手动「存入历史」；存的是**当时的输入参数 + 结果**，回填能把参数原样带回。历史支持备注、归账本（默认账本 + 自建账本，可跨账本筛选）、分享单条、删除单条、清空全部，上限 300 条。
- 收藏：星标把计算器固定到门户「常用」区，减少翻找。
- 导出：CSV（长表：时间 / 计算器 / 账本 / 备注 / 类型 / 项目 / 数值，带 BOM，Excel 与 WPS 双击不乱码，结果按原参数重算后逐行落表）与纯文本（含算式与政策提示）。文件落 `cache/exports/寻烬-税务计算-20261112-1127.csv|txt` 再交给系统分享面板，和树导出共用同一条 `.../transfer` 通道，没有新增原生代码。
- 合规：首次进门户弹一次免责声明（`tax_disclaimer_ok_v1` 记住），门户与计算页页脚常显「政策口径 2026.11（适用 2026-01-01 ~ 2027-12-31）」+ 免责原文；每个计算器尾部有 2–3 条易错点；数据只存本机。

**政策口径**（`tax_rules.dart` 顶部注释里带公告编号，改政策只改这个文件）：

- 财政部 税务总局公告 2026 年第 10 号：2026-01-01~2027-12-31 小规模起征点月 10 万 / 季 30 万、3% 减按 1%（不含销售/出租不动产、转让土地使用权），该公告同时废止 2025-12-31 前的国内环节增值税优惠文件；
- 2023 年第 12 号：小微「减按 25% 计入 + 20% 税率」= 实际 5%，六税两费减半，均至 2027-12-31；
- 2023 年第 30 号：全年一次性奖金单独计税至 2027-12-31；
- 《印花税法》（2022-07-01 施行）税目税率表；
- 个税：综合所得七级、经营所得五级、劳务报酬预扣三级、2023 年提高后的专项附加扣除标准。

**本版不做**（避免给出没有依据的结论）：Android 桌面小组件（AppWidget）、商品清单批量导入、税负率行业参考区间（没有权威数据源，不编造）。


<a id="sec-14"></a>
## 记账

主页在「税务与利润」卡片下面又加了一张「记账」入口卡（`home_page.dart` 里第三张 `_EntryCard`），点进去是独立页面；三个 Tab、玻璃底栏、便签、认知树、税务全都没动。记账自己的代码全在 `lib/ledger/`，与既有模块没有交叉依赖。

```
lib/ledger/
├── models/ledger_models.dart   # 账本 / 流水 / 分类 / 账户 / 预算 / 周期规则 + L 金额日期格式化
├── data/
│   ├── ledger_defaults.dart    # 12 个支出分类、6 个收入分类、4 个账户
│   ├── ledger_icons.dart       # 34 个图标 key + 12 种分类配色
│   ├── amount_calc.dart        # 金额栏里的 + - × ÷ 解析（结果是分）
│   ├── ledger_store.dart       # 单键 JSON 存储（多账本 v2）、组合查询、统计、周期补齐、备份恢复
│   └── ledger_export.dart      # CSV（带 BOM）/ 全量备份 JSON，走 transfer 通道分享
├── pages/
│   ├── ledger_page.dart        # 主页：本月概览 + 账户余额条 + 时间轴 + 筛选 + 多选批量
│   ├── ledger_edit_page.dart   # 记一笔：自绘键盘 + 分类格 + 账户同屏
│   ├── ledger_stats_page.dart  # 统计：收支三格、环形饼图、排行、近 6 月双折线、预算
│   ├── ledger_settings_page.dart # 分类 / 账户 / 预算 / 周期 / 数据区
│   └── ledger_lock_page.dart   # 账本锁
├── widgets/ledger_widgets.dart # 数字键盘、环形饼图（CustomPainter）、双折线、金额文字
├── services/ledger_native.dart # biometric + 快捷方式的原生通道
└── ledger_router.dart          # 统一入口：先读账本，再按账本锁决定先进锁屏还是目标页
```

**存储**：只写 `shared_preferences` 的 `ledger_data_v1` 一个键（整份 JSON，`v: 2`），每个账本各自保留最近 20,000 条（原来是 5,000，按 531 笔/年算只够 9 年，太紧；超限按时间留最近的，不做归档 UI，真到那一步先导出备份再分账本）；金额一律以「分」的 int 保存，展示时再转元，避免浮点误差对不上账。没有引 sqflite 等原生数据库插件。

**多账本**：

- 数据口径：流水、账户、月度预算、周期规则都带 `bookId`，各账本完全隔离；分类是**一套全局主数据**，账本只在 `LedgerCategory.hideIn` 里标记「本账本不用」，其他账本照旧；删除分类仍然全局生效（流水改挂「其他」）。
- 默认账本 id 固定为 `bk_daily`、名字「日常」。旧版单账本数据（没有 `books` / `bookId`）在 `load()` 里自动迁入「日常」，不弹提示、不丢数据；迁移前把原始串另存到 `ledger_data_v1_raw` 备查。
- 代码层面：`LedgerStore` 的 `entries` / `accounts` / `budget` / `recurring` 只返回**当前账本**，页面因此不用逐个改查询范围；导出与全部汇总才走 `allEntries` / `totalsIn(allBooks: true)` 这类显式接口。
- 只做新建 / 切换 / 改名 / 隐藏 / 删除五项，不做自定义封面；隐藏只影响主页切换条，数据保留。
- 删除是不可逆的破坏性操作，所以设了三道闸：当前账本不能删（先切走）、至少保留一本、删除前弹窗列出「N 笔流水、M 个账户、K 条周期规则 + 预算设置」并要求二次确认；删完会同时清掉分类 `hideIn` 里对该账本的引用。
- 新建账本时自带一份独立账户（现金 / 微信 / 支付宝 / 银行卡，id 为 `acc_xxx_<bookId>` 派生），预算与规则为空；首页顶部的账本胶囊点一下就切换，长按直接改名。

**录入（`ledger_edit_page.dart`）**：

- 进页键盘常驻，敲金额 → 点分类 → 保存，备注 / 时间 / 标签收在「更多」折叠区。
- 金额栏自带四则运算：`29.9+15.5` 直接出 `45.40`，保存时取整到分；支持 `00` 键、退格、单个小数点、整数最多 8 位。
- 「保存并继续」连续记账，记完停在原页清空金额、保留分类与账户；「完成」回主页。
- 顶部可按支出 / 收入 / 转账切换，转账时第二栏变「转入账户」；标题下方写明「记到 <当前账本>」，账户只从当前账本里挑。

**主页（`ledger_page.dart`）**：顶部账本胶囊（当前高亮、末尾「新建」）+ 本月支出大号数字 + 收入 / 结余 + 总预算进度条（超支转红）；账户余额横条（余额 = 期初 + 收入 − 支出 + 转入 − 转出）；按日分组时间轴，每日底部小计；筛选（类型 / 分类 / 账户 / 日期区间）+ 备注关键词搜索；长按进多选，可批量删除、改分类、改日期、改账户；单击看详情弹层。

**统计（`ledger_stats_page.dart`）**：顶部可在「当前账本 · 日常」与「全部账本」之间切换（默认只看当前账本）；收支概览三格、分类环形饼图（自绘）+ 占比排行（带进度条）、近 6 个月收支双折线、总预算与分类预算进度（超支高亮）。全部账本模式下预算块换成说明（预算按账本单独设置）。月份可前后切换。

**设置（`ledger_settings_page.dart`）**：

- 账本锁开关（指纹 / 面容）。设备没有可用生物识别时，锁屏给「关掉账本锁并进入」兜底（二次确认 + 风险说明），不会把人挡在外面。
- 账本管理：列表显示每本 N 笔流水与状态；点开可切过去 / 改名字 / 隐藏或重新显示 / 进「本账本用哪些分类」勾选页 / 删除（当前账本与最后一本不可删，删除弹窗列明将删掉的流水与账户数量）。新建账本入口同区。
- 分类管理：增删改、34 个图标、12 种配色、隐藏、拖拽排序；删除分类时该分类的流水自动改挂同类型的「其他」。列表副标题会标出「本账本不用」。
- 账户管理（只作用于当前账本）：新增 / 编辑 / 期初余额 / 删除；账户有任何流水时不允许删。
- 月度总预算与分类预算（按账本）。
- 周期记账（按账本）：日 / 周 / 月，开关 + 编辑；打开 App 或进记账页时补齐到期账单（规则各自回自己的账本），同一天重复调用不会重复生成，单次上限 400 条。
- 数据区：导入账单（微信支付年度账单 `.xlsx`，见下节）、导出 CSV（**全部账本**，表头 账本 / 日期 / 时间 / 类型 / 分类 / 账户 / 金额 / 备注 / 标签，金额是纯数字如 `12.30`，带 BOM，只看一本时按「账本」列筛选）、备份全量 JSON（`version: 2`，含 books / activeBook / budgets）、从备份恢复（整体替换，二次确认；兼容 `version: 1` 的旧单账本备份，会落到「日常」）、清空流水（**只清当前账本**，保留分类 / 账户 / 预算 / 规则）。

**安卓原生（`MainActivity.kt` + `res/xml/shortcuts.xml`）**：宿主 Activity 换成 `FlutterFragmentActivity`（BiometricPrompt 的硬性要求），新增 `com.example.studyapp/ledger` 通道（`isBiometricAvailable` / `authenticate` / `pendingShortcut`，回调 `shortcut`），`onCreate` 读冷启动的 `shortcut` extra、`onNewIntent` 转发运行中的快捷方式。桌面长按图标有三个入口：记支出 / 记收入 / 本月账单（`shortcuts.xml` 三条，label 在 `res/values/strings.xml`）。

**依赖变化**：`androidx.biometric:biometric:1.1.0`（只为一个指纹弹窗；不加它就得自己写 BiometricPrompt 的桥接）。

**测试**：`test/ledger_amount_expr_test.dart`（四则运算、一元负号、除零、浮点误差、格式化）+ `test/ledger_store_test.dart`（默认账本、余额与转账、区间合计、关键词、批量改、删分类改挂、账户占用保护、排序落库、预算、周期补齐与 400 上限、备份恢复、多账本隔离 / v1 迁移 / 分类本账本隐藏 / 全部汇总 / 只清当前账本 / 删除账本连带清理 / 当前账本与最后一本不可删 / v2 备份与 v1 备份导入）+ `test/ledger_export_test.dart`（CSV 的 BOM、账本列、特殊字符转义、金额纯数字）共 35 项；全量 140 项通过。

**跨页刷新**：记账主页与统计页都订阅了 `LedgerStore`（`addListener` + `dispose` 里摘掉），在设置页清空流水、改分类、改预算之后返回，页面数字与列表立刻是新的。


<a id="sec-15"></a>
## 账单导入（微信支付 xlsx）

入口：记账设置 → 数据 → 「导入账单」。整条链路是「系统选择器选文件 → 解析 → 对账预览 → 确认写入」，不联网、不解析失败也绝不半截写入。

```
lib/ledger/
├── data/bill_models.dart   # BillRow / BillSummary / BillDoc / BillDirection，金额一律 int 分
├── data/bill_parser.dart   # xlsx → BillDoc（前 80 行扫表头，11 列按列名映射，说明区正则取汇总）
├── data/bill_import.dart   # BillImporter.plan / apply、billTypeOf、去重、分类、账户、退款配对、对账
└── pages/ledger_import_page.dart  # 选文件 / 文件信息 / 对账逐项 / 待写入分型 / 分类预览 / 提示 / 确认导入
```

**解析**（`bill_parser.dart`）：

- `Excel.decodeBytes` 读字节；表头不写死行号，在前 80 行里找同时含「交易时间」与「收/支」的行，所以微信改版加说明行也不怕。
- 列按名字映射（交易时间 / 交易类型 / 交易对方 / 商品 / 收/支 / 金额(元) / 支付方式 / 当前状态 / 交易单号 / 商户单号 / 备注），少关键列直接报「不是微信账单」。
- 时间兼容 `DateTimeCellValue`、`DateCellValue`、Excel 序列号、纯字符串；金额兼容 `¥1,234.56` 与千分位。
- 说明区的昵称、时间范围、共 N 笔、收入 / 支出 / 中性三项用正则取，用于后面逐项对账。
- `goodsText` 会把 `PCD主扫-xxx` 这类流水号从商品字段里滤掉；`refundedCents` 同时兼容「已退款¥1.88」与「已退款(¥1.88)」两种文案。

**映射与口径**（`bill_import.dart`）：

- 收入 / 支出按「收/支」列；`中性交易`（提现、充值）转成 `EntryType.transfer`：零钱提现记「微信 → 该银行卡」，零钱充值记「该银行卡 → 微信」，不进收支统计。
- 分类规则：转账 / 红包 →「人情」（`cat_social`）；食堂 → 餐饮、超市便利店 → 日用、电信 → 通讯、淘宝/拼多多/抖音电商 → 购物、文具学校 → 教育、药/医院 → 医疗、健身游戏 → 娱乐、交通 → 交通（正交通勤），其余落「其他」；收入红包 → 红包，其余收入 → 其他收入。
- 账户：支付方式为 `/` 或「零钱」的走现有「微信」账户；银行卡按支付方式原文建账户（如「招商银行储蓄卡(4617)」，图标 `bank`），缺哪个补哪个。
- 去重：按 `externalId`（交易单号）**在当前账本内**比对，重复的只计入「已导入过、跳过」，二次导入同一份账单新增 0 笔。去重范围限定当前账本是有意为之：同一份账单在别的账本导过，不代表这个账本已经有，切个账本再导照样能进（这一条是后补的修复，之前跨账本比对会把整份账单误判成「全都导入过」）。
- 退款配对：同金额优先，其次同商户且支出额 ≥ 退款额，窗口 60 天；配对后原支出标 `refunded = true`（退款行本身仍作为收入写入，便于对账）。
- 对账：用 `BillPlan.reconcile` 逐项比「账单说明区自带汇总」与「本次计划写入 + 账本里已存在的同号流水」，四项（总笔数 / 支出 / 收入 / 中性）全绿才显示「与账单自带汇总一致」，不一致就把差的数字标红。
- 写入：`BillImporter.apply` 先补账户，再 `LedgerStore.addEntries` 一次性 `addAll` + 一次落盘（531 条不会触发 531 次写盘）。

**模型改动**（`LedgerEntry`）：新增 `externalId`（JSON 键 `ext`）与 `refunded`（JSON 键 `rf`，仅 true 时写）。旧备份缺这两个键时读成 `''` / `false`，已用测试覆盖。

**原生改动**（`MainActivity.kt` / `transfer_service.dart`）：`transfer` 通道加 `pickDocument`（`ACTION_OPEN_DOCUMENT`，MIME 只给 xlsx/xls/csv/octet-stream，请求码 2005）；选中后把文件复制到 `cacheDir/imports/bill_<ts>.<ext>` 再回 `{name, path}`。原来的 `pickTreeFile` 是按 UTF-8 文本读的，读 xlsx 会乱码，所以另开了这条二进制通道。

**依赖**：`excel: ^4.0.6`（纯 Dart，连带 `archive` / `xml` / `petitparser`），不引原生代码。

**端上实测**（模拟器 Medium_Phone_API_37.0，装的是本版 release 包）：选 `/sdcard/Download/wechat_bill_2026.xlsx`（就是桌面那份真实账单）→ 解析 531 笔，对账四项全绿（支出 6,430.76 / 收入 5,233.99 / 中性 2,189.07）；待写入 389 / 121 / 21，退款配对 11 组；分类预览人情 3,400.68、购物 820.99、日用 502.85、餐饮 502.30、其他 498.52、通讯 351.71、娱乐 248.80、医疗 74.91；确认后写入 531 笔并新建「招商银行储蓄卡(4617)」；返回主页 11 月支出 195.24 / 收入 240.30，与账单 11 月数字一致；`force-stop` 重启后流水仍在；再导同一份 → 已导入过 531 笔、合计新增 0 笔。

### 统计四口径（`ledger_breakdown.dart`）

统计页在收支概览下面多了一张「口径拆分」卡，数据全部由 `LedgerBreakdown.of(store, from, to, allBooks:)` 现算，不落库、不改原有字段：

- **真实消费** = 支出 − 人情支出 − 已退款原支出。这是这张卡的主数字，下面注明「N 笔 · 已剔除人情往来与退款原单」。
- **人情往来**：支出侧取 `cat_social`（转账 / 红包），收入侧取红包类，两个方向分别合计与笔数。
- **资金搬运**：`EntryType.transfer`（零钱提现 / 充值）的绝对值合计与笔数，说明里写明「不计收支」。
- **退款冲抵**：`refunded = true` 的原支出合计，加带「退款」标签的退款收入合计；部分退款也只按原单金额扣一次。

概览三格（收入 / 支出 / 结余）仍是账单原始口径，方便和微信账单逐笔对得上；要判断「我这个月到底花了多少」，看「真实消费」。

### 月视图 / 年视图与统计区间

统计页标题栏右侧有一组「月 / 年」小胶囊，和「当前账本 / 全部账本」同一行：

- **月视图**：默认状态，区间长度为 1 个月，左右箭头翻月份，所有卡片按该自然月汇总，预算进度按月上限算。
- **年视图**：标题变成「2026 年」，箭头翻年份，所有卡片（概览、口径拆分、构成饼图、Top 商户、碎笔）按整年 1 月 1 日到次年 1 月 1 日汇总；趋势图只画今年已过的月份（往年画满 12 个月，不把未来月份画成 0）；预算块换成「年度消费 + 月均（按已过的 N 个月算）」，因为预算本身是按月设的，拿月上限硬套 12 个月会失真。
- 空态文案跟着周期走：单月说「这个月没有…」，区间说「这段时间没有…」，年视图说「今年没有…」。

**统计区间（整页生效）**：趋势标题右侧有一个「本月 / N 个月 / 3–9 月」胶囊，点开是「统计区间」面板：上面两格分别选**起始月**和**结束月**（点开是最近 36 个月的列表，选完自动回面板），下面一排「本月 / 近 3 个月 / 近 6 个月 / 近 12 个月」快捷项，最后点「应用」。起止选同一个月就是单月视图，否则就是跨月区间，两个方向都支持（3 月到 9 月、去年 12 月到今年 2 月都行）。

区间不是趋势图的开关，而是整页的时间范围：`from = 起月月初`、`to = 止月月末 + 1ms`，概览三格、口径拆分、支出构成饼图与排行、Top 商户、碎笔、趋势全部用同一个区间取数（趋势点数就等于区间月数）。止月是本月时标题写「近 N 个月」，否则直接写区间（「2026 年 3 月 – 9 月」），下面多一行区间明细，跨年时两个年份都带上。左右箭头从翻一个月改成整段窗口前后平移一个月（近 5 个月在 11 月是 7–11 月，点左箭头变 6–10 月）。年视图下不显示这个胶囊，年视图固定整年。

**区间会记住**：月/年视图模式和区间月数存进本机（跟账本数据同一个 JSON 的 `statsMode` / `statsSpan` 两个字段），退出重进统计页还是上次那个跨度，止月仍跟当前月对齐（选过 3–9 月的固定窗口，重启后回到「近 7 个月」而不是停在 9 月，避免打开就看到一个过期的窗口）。导出 JSON 备份时这两项也一起写进去（`backupJson` 的 `statsMode` / `statsSpan`，恢复时按备份值还原；旧备份没有这两项就退回默认单月）。

**点进去看流水（下钻）**：支出构成里每一行分类、Top 商户里每一行商户都能点开，底部弹出该区间内这一项的流水（日期时间、商户、商品、金额），标题下写「近 7 个月 · 22 笔 · 合计 ¥760.69」。只读，不改任何口径：分类按 `categoryId` + 当前饼图的支出/收入切换取数，商户按备注首段匹配（和 Top 商户的聚合规则一致，即 `LedgerBreakdown.merchantOf`），跨账本汇总时同样跨账本。列表里备注拆两段显示：首段是商户名，第二段是商品（导入流水第二段的「商户单号 xxx」直接不显示）；已退款的行显示「已退款」并把金额划线，转账 / 红包这类标签保留。面板标题下面还有一行「在流水列表里看 ›」，点了就跳到记账列表页，并把同一个区间（左闭右开的 `from` / `to`）和这一项的分类 / 商户条件一起带过去。

**列表页也跟区间（不是只有统计页）**：记账列表页原本只有「本月 / 近 3 个月 / 今年 / 全部」四档，现在补了 `_Range.span`：从下钻跳进来时按 `initialFrom` / `initialTo` / `initialType` / `initialCategoryId` / `initialMerchant` 直接落到那个窗口，标题显示区间本身（同年写「2026 年 3 月 – 9 月」，跨年两个年份都带），箭头从翻月改成整段窗口平移一个月，点标题弹系统的起止日期选择器（选完按自然月对齐，起月取月初、止月取到月末之后 1ms）。筛选面板的时间行多了「自定义区间」这一档（选中时 chip 上直接显示当前区间），也可以从面板里开同一个日期选择器。列表页的概览三格原来是整段区间的账本合计，现在只要带了分类 / 商户 / 关键词这类筛选就跟着筛（不然一屏上「支出 ¥5,176.49」和列表里的 ¥760.69 会打架），筛选条会写清当前看的是什么（如「2026 年 5 月 – 11 月 · 支出 · 购物」「… · 支出 · 商户"淘宝平台商户"」）；面板里的「重置」会连商户条件一起清掉（商户只有下钻能带进来，面板里没有对应 chip，不清就会残留）。反过来从列表点「统计」时也会把列表当前的区间带过去（`LedgerStatsPage.initialFrom/initialTo`，优先于本机记住的跨度），所以在 3–9 月的列表里点统计，统计页仍是 3–9 月，不会跳回「近 7 个月」。



区间长度大于 1 时，底部预算块按「月预算 × 区间月数」给累计上限：一行「区间消费（N 个月）」+ `已用 / 上限` + 进度条 + 「还剩多少 · 月均多少，月预算多少」，末行注明「上限按『月预算 × N 个月』算；某个月单独超没超，切回单月看」。不引入「区间总预算」这层口径（预算本来就按月设，区间只是把月份加起来，再加一个总预算字段会出现「这个月按哪条算」的歧义）。年视图同口径：上限是月预算 × 已过月数（未到 12 月时标题写「年度消费（已过 N 个月）」）。实测近 7 个月：区间消费 ¥2,044.12 / 7,000、还剩 ¥4,955.88、月均 ¥292.01；2026 年 3–9 月：¥1,412.21 / 7,000、还剩 ¥5,587.79、月均 ¥201.74（真实消费口径，不含人情与退款原单）。实测近 5 个月：概览 ¥3,034.65 / ¥3,806.43 / −¥771.78，真实消费 ¥1,511.66（161 笔），构成合计 ¥3,806.43，碎笔 77 笔 ¥197.29，Top 商户里食堂收款累计到 40 笔。

数据层没有新增结构：`totalsIn`、`categoryTotals`、`LedgerBreakdown.of`、`trend(months:)` 本来就吃任意区间，页面只是把区间提到页面状态再统一传入。月份刻度按点数自适应：12 个点以内从末月往回每 3 个标一个；超过 12 个点只标「首个点 + 每个 1 月 + 末点」并给 1 月带两位年份（如「25年1月」），避免 24 个月里出现两个「3 月」；起始点若与第一个 1 月相邻则不标，防重叠。顺带修了 `_TrendPainter.shouldRepaint` 只比较点数和最大值的问题——以前从 6 月切到另 6 个月但点数相同、峰值相同时不会重绘，现在逐点比较月份与金额。

### 预算口径（主页概览的进度条）

主页概览的预算进度与统计页底部的「预算进度」都按「真实消费」算：`LedgerBreakdown` 的 `consumptionCents` 除以本月总预算，人情往来、提现 / 充值、已退款的原单都不占额度，两处都带一行小字「预算只算消费，不含人情往来与退款原单」。概览三格不动，还是原始收入 / 支出 / 结余，保证结余仍是真实现金差、能和账单核对。这样安排的原因：预算管的是「花钱」，红包和转账不是消费；而结余反映手上还剩多少，必须用收支原值。分类级预算仍按分类实际支出算，不做口径投射（分类本身就是消费分类，人情单独归在「人情」下）。


### Top 商户与碎笔

- **支出 Top 商户**：按金额倒序取前 6，每行「商户 · 进度条 · 金额 · 笔数」。商户名取备注首段（导入流水是「交易对方 · 商品」，手记账单就是备注原文），已剔除人情往来与资金搬运。
- **碎笔（单笔 < ¥5）**：一行汇总「N 笔 · ¥X · 占真实消费 P%」，点「展开」列出碎笔里金额最高的 6 个商户（各自笔数与合计），再点「收起」折叠。汇总常驻、明细默认折叠，避免小额流水把页面撑长。

### 同环比（区间对比上一等长窗口）

统计页三处给增减，口径统一由 `LedgerBreakdown.deltaText(current, previous)` 产出：`+12.4%` / `−3.1%` / `持平` / `新增` / `—`。对比窗口取「前面一段同样长度」：月视图、区间视图整段左移（`prevFrom = addMonths(from, -spanMonths)`、`prevTo = from`）；年视图比去年同长度（`prevFrom = year-1/1/1`、`prevTo = year-1/(已过月数+1)/1`）。`|pct| < 0.05%` 算持平，整百分比不带小数（`3999 / 4000` 这种千分位差才算持平）。三处落地位置：概览卡底部一行（key `ledger_stats_prev_overview`，文案「较 2025 年 10 月 – 2026 年 4 月：支出 +312.7% · 收入 +135.9%」）、口径拆分的「真实消费」副标（key `ledger_stats_prev_consumption`）、支出构成的每一行右侧（key `ledger_rank_delta_<catId>`，涨转 danger 色、跌转收入绿、持平 / 新增 / — 用三级文字色）。

### 商户名归一（`ledger_breakdown.dart`）

以前同一家店在账单里写法不同就被拆成两个商户，实测两份证据：`A加游泳健身中心` / `A加游泳健身`、`莲洁超市` / `吉水县莲洁超市`（后者 59 笔合计 ¥301.45，归一前被劈成两条）。规则只做机械归并、不改动词根：

- **行政区前缀**：2–5 个汉字 + 省 / 市 / 县 / 区 / 镇 / 乡，且剥完后还剩 ≥3 字才剥（`吉水县莲洁超市` → `莲洁超市`）。
- **公司后缀**：只剥尾部（股份有限公司 / 有限责任公司 / 有限公司 / 分公司），最多剥两轮。早年版的 `^(?:[\u4e00-\u9fa5]{2,})?` 会把 `某某科技有限公司` 整串吃成空串，已改成只从尾部削。
- **包含关系合并**：短名 ≥4 字、长度差 ≤3，且短名被长名包含时，短名并进长名（4 字下限是防「超市」「食堂」这种通用词当别名）。

`LedgerBreakdown.of` 改成两遍扫描：先收集窗口内所有 expense 商户名 → `canonicalMap` 求规范名 → 再按规范名聚合，排行、碎笔、下钻都用同一份映射。下钻与流水列表的商户筛选改用 `merchantMatches(entry, target)`（等号 + 双向包含，容差同上），所以点「莲洁超市」能把 `吉水县莲洁超市` 的流水一起列出来。

### 固定支出：自动识别 + 手动标记 + 每月提醒（`ledger_fixed.dart`）

自动识别只看最近 N 个月（默认 8 个月）、当前账本、`EntryType.expense`，先剔掉人情（`cat_social` / `cat_redpacket` / 标签「红包」「转账」）与 `refunded`，按归一名 + 规范名逐月汇总。判定条件：连续月份 ≥N（默认 3，`year*12+month` 严格连续）、最近一次距今 ≤M 个月（默认 2）、各月金额 `(max−min)/avg ≤ D`（默认 10%）、平均每月笔数 ≤P（默认 2.5）、`avg > 0`；`monthlyCents = 各月之和 ~/ 月数`。手动标记（`store.fixedMarks`）不受阈值限制，手动排除（`store.fixedHides`）永不列出。

**识别条件可在设置面板里调**（`FixedRules`，五个滑杆，key `ledger_fixed_rules` → 面板 `ledger_fixed_rule_months` / `_deviation` / `_permonth` / `_lookback` / `_stale`）：连续月数 2–6、金额波动 5%–200%、平均每月笔数 0.5–5、回看 3–24 个月、最近距今 0–6 个月，另有「恢复默认」。改动即时落盘（`fixedMinMonths` / `fixedDeviationPct` / `fixedPerMonthTenth` / `fixedMaxStaleMonths` / `fixedLookbackMonths`），备份 JSON 与 `restoreFromJson` 一起带；面板底部实时显示「当前条件下自动认出 N 项：…」，关掉后卡片与区间统计立刻按新条件重算。波动上限之所以放到 200%，是因为话费这类「基础套餐 + 偶尔叠加包」的固定支出月份间能翻倍，卡在 100% 永远认不出来。

> 本机 531 笔数据下默认条件自动识别是 0 项，不是 bug：中国电信逐月 2994 / 2994 / 5988 / 2096 / 3234 / 5988 / 2994 / 2994 / 2895 / 2994（4 月缺失、笔数 1–3 浮动），`A加游泳健身中心` 只有 2026-07 一笔 20000。用 `bill_check.py` 按月统计确认过。手动标了「中国电信」之后，即使把波动放宽到 115%，自动项仍是 0——因为它已经走手动通道，不再参与自动判定（这是设计，不是漏算）。

> 默认阈值偏严是有意的保守值，宁缺勿滥；实际能自动收进来的通常是「每月同一天、金额几乎不变的房租 / 话费包月 / 会员」。本机数据不满足时，可以手动标，也可以在上面那个面板里放宽条件。

提醒不复用便签通道——`MemoAlarms.replaceAll` 是整表覆盖，借它排记账闹钟会顶掉便签待办。新建 `LedgerAlarms.kt`（prefs `ledger_alarms`、渠道 `ledger_fixed_reminders`「固定支出提醒」、action `com.example.studyapp.LEDGER_ALARM`、探针 id `920000001`）+ `LedgerAlarmReceiver` / `LedgerBootReceiver`，在 `AndroidManifest.xml` 注册；`MainActivity` 记账通道加 `hasNotificationPermission` / `requestNotificationPermission` / `syncAlarms`（整表覆盖并返回条数）/ `diagnoseAlarms` / `testAlarm`（15 秒探针），`setup` 时 `LedgerAlarms.ensureChannel(this)`。Dart 侧在 `services/ledger_native.dart` 加同名方法，统计页 `_syncFixedReminders()` 在页面加载后与开关 / 提醒日变动时重排未来 3 个月（id `930000 + (year%100)*10000 + month*100 + day`）。

端上实测：`dumpsys alarm` 里 `LEDGER_ALARM` 恰好 3 条（2026-12-01 / 2027-01-01 / 2027-02-01 09:00，`POST_NOTIFICATIONS granted=true`；其余同 tag 条目都是取消历史 `Reason=alarm_cancelled` 或 `pi_cancelled`，重装 `install -r` 后重排也没留下重复）；点「试一条通知」20 秒后通知栏出现「固定支出提醒 · 固定支出测试提醒」；手动勾「中国电信」后卡片显示「每月约 ¥33.13 · 1 项 / 中国电信 · 7 个月 · 每月 ¥33.13 / 每月 1 日提醒已开」（7 个月 = 8 个月回看窗口里实际命中的月份数）。识别条件面板实测：打开时五条滑杆停在默认（3 月 / 10% / 2.5 笔 / 8 个月 / 2 个月）、底部「当前条件下自动认出 0 项」，把波动拖到 115% 后外层摘要立刻变成「连续 3 月 · 波动 ≤115% · 每月 ≤2.5 笔 · 回看 8 个月（默认）」去掉「（默认）」，`am force-stop` 重启后仍是 115%，点「恢复默认」五条滑杆回默认值且按钮变灰。

### 备份与数据提醒（`ledger_store.dart` + 记账页）

store 记 `lastBackupAt`（`lastBackup` 键）、`backupDueDays = 30`、`backupDue` = 有流水 &&（从未备份或 ≥30 天）。记账页在账本切换条下插一条提示（key `ledger_backup_hint` / `ledger_backup_now` / `ledger_backup_later`）：文案「还没导出过备份 · 账目只存在本机，建议导一份 JSON 备份」，点「备份」直接导出 JSON 后 `markBackedUp()`，点「×」本次收起（`_backupHintHidden`）。设置页「备份到文件」成功后同样标记，副标题显示「还没备份过 / 上次 N 天前」。备份 JSON 与 `restoreFromJson` 都带上了 `fixedMark` / `fixedHide` / `fixedRemind` / `fixedRemindDay` 与五个识别条件键（`fixedMinMonths` / `fixedDeviationPct` / `fixedPerMonthTenth` / `fixedMaxStaleMonths` / `fixedLookbackMonths`）以及 `lastBackup`。

### 分类规则记忆（build28）

在流水里改一次分类，就顺手把「商户 → 分类」记下来；以后导入账单遇到同一个商户，先按规则分，不再落回关键词。

- 规则表：`ledger_store.dart` 的 `Map<String,String> categoryRules`（prefs 键 `categoryRules`），`setCategoryRule` / `removeCategoryRule` / `clearCategoryRules` 增删清。商户名统一过 `LedgerBreakdown.normalizeMerchant`（`static String merchantNameOf(LedgerEntry)` 取备注首段归一），所以「吉水县莲洁超市」和「莲洁超市」是同一条规则。
- 命中：`ruleCategoryFor(merchant)` 先精确匹配，再试「包含且长度差 ≤3」的写法；规则指向的分类被删掉时返回 `null`（不拿失效 id 去分）。
- 学习：`learnCategoryRules(entries, categoryId)` 只学支出（收入、红包、转账不学，空备注不学），返回本次新记住的商户名，UI 拿它拼 toast。
- 导入：`bill_import.dart` 的 `_draftOf(r, warnings, store)` 在支出分支先查 `store.ruleCategoryFor(归一后的交易对方)`，命中就用规则分类并给 `BillDraft.byRule = true`；`BillPlan.ruledCount` 统计这批里有多少笔是按规则分的，导入预览页在「将要写入」里多一行「按记住的规则分好 N 笔」。没命中的仍走原来的关键词表。
- 历史重分：`countRuleableEntries()` 数当前账本里「规则分类 ≠ 现在的分类」的支出笔数，`applyCategoryRulesToEntries()` 一次改完并返回条数；两个口径都只看当前账本，跟批量改分类一致。
- 入口：明细弹层多了「改分类（顺手记住这家商户）」（key `ledger_entry_change_category`），分类选择面板抽成 `_pickCategory({title})`（sheet `ledger_pick_category`、每个 chip `ledger_pick_cat_<catId>`）；批量改分类 `_batchCategory` 也走同一个面板，改完同样学习，toast 变「已把 N 笔改到「X」，记住 M 家商户」。
- 设置页「分类」段多一行「分类规则记忆」（副标「还没记过规则 · 在流水里改一次分类，同一商户下次自动套用」/「已记住 N 家商户，导入账单时优先按它分」），点开是 `_openCategoryRules()` 面板（`ledger_category_rules_sheet`）：每条规则一行（`ledger_category_rule_<商户名>`）点一下删单条，底部「重分 N 笔 / 历史已一致」（`ledger_category_rules_apply`）与「清空记忆」（`ledger_category_rules_clear`），两项都带确认弹窗。
- 落盘与备份：`categoryRules` 写进 `_save()`、`backupJson()`，`_readCategoryRules(j)` 在 `_applyJson` 与 `restoreFromJson` 里各调一次，`_applyEmpty` 清空。

**端上实测**：11 月 13 日那笔「吉水县莲洁超市 3.60」原为日用，明细里点「改分类（顺手记住这家商户）」选餐饮 → 列表首行变「餐饮」→ 设置页副标变「已记住 1 家商户，导入账单时优先按它分」→ 面板列出「莲洁超市 → 餐饮」、底部「重分 71 笔 / 清空记忆」（71 = 当前账本里莲洁超市仍记为日用、会被规则改掉的支出笔数）→ `am force-stop` 重启后规则仍在。演示完把规则点掉、那笔改回日用，模拟器回到干净基线。

**已知差异**：规则只作用于支出侧（收入侧不走规则）；规则不区分账本（分类本身也是全局一套）；按规则重分要用户自己点，导入与新建时不会自动回改历史流水。

**分类预算在区间 / 年视图下的上限**

`_catBudgetRows(palette, monthsCount, from, to)` 追加在区间预算块与年预算块末尾：标题「分类预算（月预算 × N 个月）」（key `ledger_span_cat_title`），每类一行（key `ledger_span_cat_<catId>`）给出 `已用 / (月预算 × N)` 与进度条，超支转红。端上实测：给「餐饮」设 200 元/月的上限后，7 个月区间块显示「餐饮 343.30 / 1,400」，年视图（已过 11 个月）显示「餐饮 502.30 / 2,200」。

### 时间轴「已退款」

`refunded` 的支出在时间轴上：金额划掉并转灰，右下角加一个浅红「已退款」小角标；副标题不再重复「已退款」标签（避免一处信息出现两次）。

**端上实测（第二步）**：同一份 531 笔流水，11 月统计页显示 真实消费 ¥175.99（27 笔），比原始支出 ¥195.24 少 19.25，正好是当月人情往来；碎笔 14 笔 ¥44.63、占真实消费 25.4%，展开后 吉水县莲洁超市 8 笔 ¥25.13、食堂收款 5 笔 ¥18.50；10 月时间轴上拼多多 86.45 / 17.55 两笔退款原单都带「已退款」角标且金额划线。

**还没做的**：

- 主页概览三格仍用原始支出口径（含人情），只有预算进度切到了真实消费；如果连概览也想只看消费，还需要再改一处。
- 只认微信导出的 xlsx，支付宝 CSV / 银行流水还没做 adapter（分类规则记忆已在 build28 落地，见上文）。
- 导入的流水期初余额按 0 算，所以一年流水全进「微信」账户后余额会显示负数；到设置里把「微信」账户的期初余额填成当前零钱余额即可对上。



<a id="sec-16"></a>
## 倒计时与纪念日

主页第四张入口卡（`Icons.event_note_rounded`，副标题「还剩几天 · 已过几天 · 农历与提醒」），点进去是独立模块，全在 `lib/countdown/`。这是本轮唯一改动的已有 Dart 文件（`home_page.dart` 加了这张卡，卡片区从固定 Column 改成 `Expanded > SingleChildScrollView`，四张卡在矮屏上可滚动、标题栏仍在滚动区外）。

```
lib/countdown/
├── models/countdown_models.dart   # 重复 / 模式 / 单位 / 分类 / 事件 + JSON
├── data/
│   ├── countdown_lunar.dart        # 农历文案、农历→公历、节假日（封装 lunar 包）
│   ├── countdown_store.dart        # 单键 JSON 存储、自动归档、备份 JSON
│   └── countdown_export.dart       # CSV / JSON 分享、文字卡片图
├── engine/countdown_engine.dart    # 日期算术、重复推算、工作日、日历时长
├── services/
│   ├── countdown_native.dart       # 通知 / 闹钟 / 小组件通道（全部容错）
│   └── countdown_reminder.dart     # 提醒排期 + 小组件快照
├── pages/                          # 列表 / 新建编辑 / 详情 / 归档
├── widgets/countdown_widgets.dart  # 顶栏、卡片、chip、信息行、空态
└── countdown_router.dart           # 统一入口：先 load 再同步提醒，再进列表
```

**双模式**：`countdown`（目标在未来，显示「还剩 N 天」）与 `countUp`（目标在过去，显示「已过 N 天」）同一个列表、同一个编辑页，新建时切换。

**重复**：不重复 / 每天 / 每周 / 每月 / 每年 / 每年农历。月与年重复把 31 号夹到当月最后一天；农历重复按「同月同日」往后推（闰月读成正数，不参与重复），农历小月没有 30 号时自动落到 29 号。

**口径（页面底部与详情页都写明）**：
- 天数按**本机时区**的自然日算，不做指定目标时区；
- 「含当天」开关：打开后目标当天算 1 天（生日当天算满一年），关掉则当天显示 0 天；
- 「按工作日」：周六周日不算、法定节假日不算、**调休上班日算**（`lunar` 包的 `HolidayUtil.getHolidayByYmd` + `isWork()`）。节假日数据覆盖 2001 年底至 2027 年国庆，**表外年份退化为只排除周末**；
- 自动归档只针对「倒计时 + 不重复」且目标日已过的条目，纪念日（正计时）永远留在主列表；建条目时就选了过去日期的（`createdAt` 晚于目标日）不归档，避免从归档恢复一次又被收走。
- **模式与日期打架的处理**（v2 修复）：不重复的条目只有一个日期，日期在未来就该是倒计时、已经过去就该是正计时。编辑页在模式与日期打架时当场给出提示（「已过去 N 天」「还没到，还有 N 天」）并提供「改成正计时 / 改成每年重复」快捷按钮；点保存还会再拦一次，可选「改成每年重复 / 改正计时 / 改日期」。展示层统一用 `CountdownEngine.effectiveMode()` 按日期算实际模式，所以旧数据里的「倒计时 + 过去的日期」会显示成「已过 N 天」，不会再出现「还有 -30 天」这种自相矛盾的文案。列表大号数字、详情页大号/精确时长/工作日、分享卡片、提醒正文、桌面小组件快照、CSV「模式」列全部走同一个判定。

**提醒与通知**：每个事件可设「提前 N 天」+「当天」+ 当天提醒时刻，排期取未来 1~3 次发生时间，去重后按时间升序。**只排未来时刻**：配置的提醒时刻在保存时已经过去，这一次不会补发，重复条目直接排到下一次发生日。详情页因此加了一行「下一次提醒」+ 一句说明（排上了就写具体到分钟，排不上就写「没有可排的未来时刻」和原因）；编辑页在「提醒时刻」落在今天且已过时也会当场提示。没有引 `flutter_local_notifications`，直接走原生：

- `MainActivity.kt` 新增 `com.example.studyapp/countdown` 通道（`hasNotificationPermission` / `requestNotificationPermission` / `schedule` / `cancel` / `syncAlarms` / `updateWidgets` / `openNotificationSettings` / `diagnose` / `openExactAlarmSettings` / `openAutoStartSettings` / `openBatterySettings` / `testAlarm`）；
- `CountdownAlarms.kt` 用 `AlarmManager` 挂精确闹钟（有 `canScheduleExactAlarms` 判断，拿不到精确权限时退化），通知渠道 id `countdown_reminders`、名称「倒计时提醒」；
- `CountdownAlarmReceiver` 到点发通知，`CountdownBootReceiver` 在开机 / 应用更新后重挂闹钟（`BOOT_COMPLETED` + `MY_PACKAGE_REPLACED` + `QUICKBOOT_POWERON`）；
- Android 13 起首次进列表页会请求 `POST_NOTIFICATIONS`，被拒只在页面提示，不挡使用。

**提醒自检（v3）**：真机上「权限都开着却没弹」多半是通道被 ROM 或用户改成静音、锁屏不显示、精确闹钟被关，光靠文案让用户自己翻设置等于没查。详情页提醒卡因此多了一行「系统检查」，通过 `diagnose` 读出真实状态：通知是否授权、`countdown_reminders` 通道的 importance / 声音 / 振动、`canScheduleExactAlarms`、已排闹钟条数与最近一条时间；有问题直接写出来，并提供「通知设置」「闹钟与提醒」「重新检查」三个按钮。另有「15 秒后试一条」——用固定探针 id 挂一条 15 秒后的真闹钟，走完整 `AlarmManager → CountdownAlarmReceiver → 通知` 链路，用来区分「排期没排上」和「通知被挡」。

**时刻的写法（v3）**：时间选择器是 12 小时制，`上午 12:00` 对应 `hour = 0`（午夜零点），`下午 12:00` 才是中午，旧版页面把 0 点写成 `0:00`、详情页写成 `00:00`，与选择器看到的「12」对不上。现在统一走 `CountdownEngine.hourMinuteText`，按中文时段输出：`凌晨 0:00` / `早晨 6:00` / `上午 9:00` / `中午 12:00` / `下午 5:00` / `晚上 9:06` / `深夜 11:59`，编辑页「提醒时刻」「具体时间」、详情页提醒行与说明全部同源；编辑页在提醒时刻下方还写明了「中午 12:00 请选下午 12:00」。`dateTimeTextWithClock` 保证零点也带时间，不会只剩日期。

**划掉后台不响（v4）**：真机现象是「App 挂在后台能响，从最近任务划掉就不响，重新进 App 才看到那条通知」。原因不在排期，而在进程能不能被闹钟拉起：

- 声明 `USE_EXACT_ALARM`（本应用是提醒/日历类工具，Android 13+ 声明即视为已授予精确闹钟），不再依赖系统的「闹钟与提醒」开关，也就不存在「关了开关→静默退化成非精确闹钟→晚几分钟甚至更久」这条链路；原有的 `SCHEDULE_EXACT_ALARM` 保留，低版本与用户手动授权都还能用。
- 小米 / 红米、OPPO、vivo、华为 / 荣耀这类 ROM 的「自启动」关着时，`AlarmManager` 的广播无法拉起被杀掉的进程，闹钟到点没人接，通知自然不弹；重进 App 时那条过期广播才被重新投递，看起来就是「进去才弹」。这是 ROM 行为，App 无法绕过，只能引导 + 自检：
  - `diagnose` 增加 `batteryUnrestricted`（`PowerManager.isIgnoringBatteryOptimizations`）、`aggressiveRom`、`romName`；
  - 详情页提醒卡新增「后台限制」行（未豁免时红字），并在这类机型上补一句说明「划掉后台会冻结进程，到点没人接」；
  - 按钮加「自启动」（`CountdownAlarms.openAutoStartSettings`，按小米/华为/OPPO/vivo/realme/魅族/一加各自的组件名依次尝试，全失败退回应用详情页）与「电池不受限」（`ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`）。
- 另外补了 `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` 权限（只用于弹出上面那个系统确认框）。

**列表外观与筛选收纳（v5）**：按「进来先看到标题栏和内容」重排列表页。

- 去掉卡片左侧那条 5px 的分类色竖条（它把卡片切出一条色带，视觉上最抢眼）。分类改由标题下第二行的一枚 6px 分类色点 + 分类名承担：`● 生活 · 2026-11-13 · 周五 · 农历十月初五`；重复条目的「每年 / 农历」标签仍用分类色做浅底。归档页同步改成同一口径（`● 分类 · 日期 · 重复`），不留两套样式。
- 筛选与排序从三行 chip 收成一行两个下拉胶囊：左边 `全部 ▾`（选中具体分类后胶囊显示分类色点 + 分类名），右边 `最近 ▾`；点开都是底部选择面板（`showAppSheet`），排序项带一句口径说明。首屏因此少掉约 100px 控件。
- 「手动」排序换成与认知树文件夹同一套拖拽手感（`lib/widgets/spring_reorder_list.dart`，泛型的等高行版本）：长按卡片并轻微放大、跟手移动，其余卡片按插入位置用弹簧曲线让位，松手落位；长按但没拖动就抬手仍弹原来的操作菜单。因为让位计算按等高槽位走，手动排序时卡片高度固定为 74（行距 84），标题与日期都限一行。
- 端上踩到并修掉的一个坑：卡片自己挂着「长按弹操作菜单」的 `GestureDetector`，它比外层拖拽列表更靠内，长按会先被它赢走，表现是手动模式下长按只会弹菜单、拖不起来。修法是 `_card(e, dragMode: true)`——手动模式下卡片不接管长按，长按即起拖，没拖动就抬手由列表回弹同一个菜单。

**桌面小组件**：三个 `AppWidgetProvider`（1×1 / 2×2 / 4×2，`res/xml/widget_countdown_*_info.xml`，`updatePeriodMillis=0` 由 App 主动刷），Dart 侧把「最近 5 条（按剩余天数升序）」的快照 JSON 交给原生写进 `SharedPreferences`，再显式广播刷新；标题 / 天数 / 副标题 / 页脚分别渲染。背景半透明、跟随系统深浅色。

**分享与导出**：详情页「分享卡片」用 `RepaintBoundary` 截图（`pixelRatio: 3`），走已有 `share` 通道的 `shareImage`；列表页可导出 **CSV**（标题 / 模式 / 目标日期 / 时间 / 农历 / 分类 / 重复 / 提醒 / 按工作日 / 含当天 / 状态 / 备注，带 BOM、引号转义）与 **JSON 备份**，文件落 `cache/exports/` 后走 `transfer` 通道分享。

**数据**：只写 `shared_preferences` 的 `countdown_data_v1` 一个键；默认 5 类（生日 `#E8618C` / 节日 `#E0A33E` / 工作 `#4A7DFF` / 生活 `#37B26C` / 学习 `#8B5CF6`），可改名改色；上限 2,000 条，超出淘汰最旧。

**原生改动（都已在你拍板的范围内）**：`AndroidManifest.xml` 加 6 个权限（`POST_NOTIFICATIONS` / `SCHEDULE_EXACT_ALARM` / `USE_EXACT_ALARM` / `RECEIVE_BOOT_COMPLETED` / `VIBRATE` / `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`）与 5 个 receiver；`MainActivity.kt` 加通道与权限回调；`res/values/strings.xml` 加 4 条（小组件描述与渠道名）；`pubspec.yaml` 加 `lunar: ^1.7.9`。除此之外没有动任何已有代码。

**测试**：`test/countdown_engine_test.dart`（16 项：含当天与正计时、月/年夹日、每天每周不停在过去、农历与闰月、农历小月回退、工作日含调休、日历时长拆分，以及 5 项「模式与日期打架」）+ `test/countdown_store_test.dart`（9 项：默认分类、增删改持久化、归档恢复、手动排序、自动归档边界与「填错日期不归档」、CSV 转义与 BOM、JSON 备份往返）+ `test/countdown_page_test.dart`（4 项：空列表新建到详情、分类筛选、详情单位切换、「填了过去的日期说已过不说还有」），共 29 项。

**本版没做（明确说明，不是漏了）**：
- 长按图标「新建倒计时」快捷方式、快捷设置磁贴：两者都要 `main.dart` 路由配合，超出「只改 home_page.dart」的白名单；
- 指定目标时区：统一按本机时区，页面不承诺；
- 小组件点击只打开 App 主页（点具体条目直达详情同样要改 `main.dart` 路由）；
- 小组件背景透明度 / 文字颜色自定义：跟随系统深浅色，没做单独配置项。

<a id="sec-17"></a>
## 极简便签

主页第五张入口卡（`Icons.edit_note_rounded`，副标题「随手记 · 待办 · 日记 · 按日期归档」），点进去是独立模块，全在 `lib/memo/`。这是本轮改动的第二个已有 Dart 文件（`home_page.dart` 只加了这张卡，原有四张卡片与滚动结构没动）。

```
lib/memo/
├── models/memo_models.dart        # 三类记录枚举 + MemoItem 全字段 + JSON
├── data/
│   ├── memo_crypto.dart           # AES-256-CBC，随机密钥与随机 IV
│   ├── memo_store.dart            # 加密落盘、回收站、手动排序、排序口径
│   └── memo_export.dart           # JSON 备份 / CSV 导出（走既有 transfer 通道）
├── engine/memo_engine.dart        # 时间文案、按日分组、区间筛选、周期统计
├── services/
│   ├── memo_native.dart           # 通道 com.example.studyapp/memo（全部容错）
│   └── memo_reminder.dart         # 待办到期排期（签名去重）
├── pages/                         # 列表 / 速记 / 日记 / 详情 / 回收站 / 月历面板 / 新建待办面板
├── widgets/memo_widgets.dart      # 顶栏、下拉胶囊、类型色点、记录卡片、空态
└── memo_router.dart               # 统一入口：先 load，再对齐闹钟，再进列表
```

**三类记录，一份数据**：`MemoKind` 只有 `quick / todo / diary` 三个值，`MemoItem` 用一套字段：`text` 是正文或待办内容，`title` 只有日记用（可空），待办另用 `done / doneAt / dueAt / sortIndex`。谁用哪些字段由页面分工，不拆三张表——这样「全部」视图能混排，统计也能一次算完。

- **随手记「启动即编辑」**：进页面直接聚焦、弹键盘（`autofocus` + 首帧 `requestFocus`，避免动画抢焦点），没有新建步骤也没有保存按钮。第一次输入非空内容才落一条记录，之后每次改动防抖 500ms 写盘，顶栏状态从「正在保存…」变「已自动保存」；空着退出不留记录，把已有记录清空再退出则进回收站。
- **日记**：独立编辑页，标题可留空（留空时列表用正文首行当标题），正文与标题都走 600ms 防抖自动保存；同一天可以写多篇，`createdAt` 落在同一天就归到同一组。正文用的是认知树文件那套富文本编辑器（`NoteEditorController` + `NoteEditor` + `NoteToolbar`）：插图片、H1/H2/H3、粗体/斜体/下划线/删除线/引用、有序无序列表、对齐、文字颜色、撤销重做、分享齐全；存储改成 `#xunji:doc:2:` 块 JSON，老纯文本日记靠 `NoteDoc.fromContent` 兼容读取，界面上一律经 `MemoItem.body` 取纯文本，看不到存储格式。
- **待办**：卡片左侧勾选框，勾上自动打 `doneAt` 时间戳并把文字划线、颜色降到次要层；取消勾选清掉 `doneAt`。清单模式下未完成在上、已完成沉底并提供「清空已完成」（有二次确认，且说明不进回收站）；未完成那一段用 `lib/widgets/spring_reorder_list.dart`（第 4 轮抽出的等高行弹簧拖拽）长按拖动排序，松手即写入 `sortIndex`。

**日期主线**：
- 时间轴按 `createdAt` 的自然日分组，组头写「今天 / 昨天 / 11月13日」+ `2026-11-13 周五` + 当日条数；组间按日期倒序。
- 三个筛选（类型 / 时间 / 排序）收在一行下拉胶囊里，点开都是底部面板，首屏只剩标题栏、胶囊行和内容。
- 时间区间支持全部 / 今天 / 本月 / 本年 / 按日历选日期；月历面板有记录的日期标圆点、今天有浅底圈，点某天直接筛到那一天，另给「全部时间」「看这个月」两个出口。
- 选到月或年时，胶囊行下面出现一条汇总：`2026年11月 · 1 篇日记 · 待办 8 完成 5（63%）· 随手记 12 条`，只统计该周期内、不含回收站的记录。
- 排序可切「最近修改 / 创建时间」，组内与组间同时换口径；选待办类型时排序让位给手动顺序。

**时间可追溯**：每条记录都留 `createdAt` 与 `updatedAt`，详情页把两者按 `2026-11-13 22:31:05` 完整展示，并写明「时间戳由系统自动记录，不能手动修改」；待办另有「完成时间」与「截止时间」两行，截止时间可在这一行补设或清除。列表卡片用 `HH:mm` 的短时间，不占版面。

**待办提醒**：`dueAt` 未到、且待办未完成时才排一条闹钟。Dart 侧算出完整清单后整表下发给原生（`syncAlarms`），原生侧 `MemoAlarms.replaceAll` 先撤旧再挂新；`MemoReminder.sync` 会先比对清单签名，内容没变就不重新下发，避免边打字边重排闹钟。

- 通知渠道 id `memo_todo_reminders`、名称「待办提醒」，与倒计时的 `countdown_reminders` 分开一套 prefs（`memo_prefs`）、action（`com.example.studyapp.MEMO_ALARM`）与接收器，两个模块互不覆盖对方的排期。
- `MemoAlarmReceiver` 到点直接发通知，不依赖 Flutter 进程活着；`MemoBootReceiver` 在开机 / 应用更新后重挂（丢掉已经过点的）。`USE_EXACT_ALARM` 等权限沿用已有声明，不新增权限。
- 第一次给待办设截止时间时问一次 `POST_NOTIFICATIONS`，被拒只提示「到点不会弹提醒」，不挡使用。

**本地加密**：只写 `shared_preferences` 两个键：`memo_enc_v1`（密文包 `{"v":1,"iv":"…","data":"…"}`）与 `memo_key_v1`（首启随机生成的 32 字节密钥，base64）。算法 AES-256-CBC + PKCS7，每次加密随机 16 字节 IV，所以同一份内容两次落盘密文不同。这层加密挡的是「数据文件被单独抽走 / 被别的程序顺手读走」，不是挡拿到整机存储的攻击者——需要更强保护时再接 Android Keystore，不在这一版假装它是更强的保护（README 与代码注释同口径）。

**回收站与导出**：删除只写 `deletedAt`，记录留在库里，回收站页显示「剩余 N 天可恢复」；加载时把超过 30 天的清掉，也可以手动「恢复 / 彻底删除 / 清空回收站」（清空有二次确认）。导出两路：JSON 备份（明文结构，含回收站条目，便于以后回灌）与 CSV（类型 / 标题 / 内容 / 创建时间 / 最后修改 / 完成状态 / 完成时间 / 截止时间 / 是否在回收站，带 BOM），文件落 `cache/exports/` 后走既有 `transfer` 通道分享。

**原生改动（都在已授权范围内，且都是「新功能接入」）**：`MainActivity.kt` 加 `com.example.studyapp/memo` 通道（`hasNotificationPermission` / `requestNotificationPermission` / `syncAlarms` / `cancel` / `diagnose` / `testAlarm` / `openExactAlarmSettings` / `openNotificationSettings`，通知权限复用已有申请流程，请求码不变）；新增 `MemoAlarms.kt`（含 `MemoAlarmReceiver`、`MemoBootReceiver`）；`AndroidManifest.xml` 加 2 个 receiver；新增 `res/drawable/ic_memo_notify.xml`；`pubspec.yaml` 加 `encrypt: ^5.0.3`（带入 `pointycastle` 与 `js`）。除 `home_page.dart` 加一张卡外，没有改任何已有模块的代码。

**测试**：`test/memo_test.dart` 21 项——模型 JSON 往返 / 标题回退 / 三类标签；加密两次结果不同且都能解回、密钥不对抛异常；引擎分组顺序、月年统计与完成率、区间筛选四种、截止与回收站文案；数据仓勾选打时间戳与取消清空、回收站恢复与彻底删除、清空已完成、手动排序、40 天前的回收站记录加载时清掉、落盘是密文而备份是明文；提醒只排「未完成 + 有截止 + 时间没到」、内容没变不重复下发；页面四组：时间轴三类型混排、类型切待办进清单并可勾选、选本月出现统计条、随手记边写边存。

**本版没做（明确说明，不是漏了）**：桌面小组件三个尺寸（1×1 快捷入口 / 2×2 今日待办 / 4×2 概览）、系统分享接入（`ACTION_SEND` 文本存成随手记）、悬浮窗速记、应用锁（指纹 / 面部）与私密分类。这四项都要动 `RemoteViews` 布局、`MainActivity` 的 intent 处理或生物识别通道，属跨文件改动，这一版先不做；`MemoRouter.openQuick / openDiary` 已经留好直达入口，接小组件时直接用。

<a id="sec-18"></a>
## 工时与工资 / 学习专注 / 体重与训练（build29）

主页在「记账」卡后面新增三张入口卡（`Icons.engineering_rounded` 工时与工资 / `Icons.timer_rounded` 学习专注 / `Icons.monitor_weight_rounded` 体重与训练），点进去都是独立模块，互不依赖记账与便签。三个模块共用一套新抽出的 `lib/widgets/module_ui.dart`：`ModuleTopBar`（56 高顶栏，返回键 key `module_back`）、`ModuleCard`（18 圆角 + 12% 描边，与既有卡片同口径）、`ModuleChip`（选中用品牌色底 + 描边）、`ModuleEmpty`（居中图标 + 一行标题 + 一行说明），所以三个页面的顶栏、卡片、chip、空态是同一套组件，不是三份手写样式。

```
lib/widgets/module_ui.dart          # 三个新模块共用的顶栏 / 卡片 / chip / 空态
lib/work/
├── models/work_models.dart         # WorkShift / WorkSettings / WorkSummary + JSON
├── engine/work_engine.dart         # 分钟数、跨零点、休息、工资与加班、发薪日、时长文案
├── data/work_store.dart            # 键 work_data_v1，上限 5000，按月筛选与摘要
├── pages/work_page.dart            # 月视图 + 摘要卡 + 按日归组 + 班次弹层 + 设置弹层
└── work_router.dart                # 先 load 再进页面
lib/focus/
├── models/focus_models.dart        # FocusSession / 科目枚举 / FocusSettings
├── engine/focus_engine.dart        # 今日 / 本周 / 连续天数 / 科目分布 / 近 7 天
├── data/focus_store.dart           # 键 focus_data_v1，上限 5000
├── pages/focus_page.dart           # 圆环倒计时 + 预设 + 科目 chips + 统计 + 最近记录
└── focus_router.dart
lib/fit/
├── models/fit_models.dart          # WeightRecord / WorkoutRecord / FitSettings（0.1kg 整数）
├── engine/fit_engine.dart          # 最新体重、较上次、均值、序列、本周统计、容量
├── data/fit_store.dart             # 键 fit_data_v1，两类各 5000
├── pages/fit_page.dart             # 体重段（当前值 + 折线 + 列表）/ 训练段（本周 4 格 + 按日）
└── fit_router.dart
```

**为什么金额和体重都用整数**：工时页的时薪与工资一律存「分」（`int payCents`），时长一律存「分钟」（不是 8.5 小时这种浮点）；体重存「0.1 kg」（`tenthKg`），训练容量 `volumeTenthKg = sets × reps × weight`。全程没有 `double` 参与累加，避免 `0.1 + 0.2` 这类误差在月末工资、体重趋势上露出来，只在渲染时除以 100 或除以 10。

### 工时与工资

- **一条班次的字段**：`WorkShift{id, day, normalMinutes, overtimeMinutes, normalHourlyCents, overtimeHourlyCents, note}`。正常工时与加班工时互不重叠，一条班次可以同时有正常段和加班段；旧数据里的 `startMinute / endMinute / breakMinutes` 只保留下来做展示与迁移，新记录的工时直接由用户填小时数（可填 8、8.5）。`endMinute < startMinute` 的旧记录仍按跨零点补 1440 分钟。
- **工资怎么算**：`payCents = normalMinutes × normalHourlyCents ~/ 60 + overtimeMinutes × overtimeHourlyCents ~/ 60`，两段各自按分取整后再相加。全局加班百分比已经删除，加班时薪直接填实际约定的金额；设置里的两个默认时薪只用于新建班次时预填，之后改设置不会改历史班次的工资。摘要卡的「平均时薪」按本月总工资 ÷ 总工时算，不是各条时薪的平均。
- **旧数据迁移**：旧 JSON 仍按 `st / en / br / hr / k` 读取。`k = normal` 的旧班次变成正常工时，`k = overtime` 的旧班次变成加班工时；旧设置 `ot`（百分比）折算成 `othr = hr × ot / 100`，所以 `hr = 1800、ot = 200` 会迁移成正常 18 元/小时、加班 36 元/小时。新 JSON 写 `nm / om / nhr / othr`，同时保留 `hr / k / ot` 降级字段给旧版本读。
- **月视图**：顶部是「‹ 2026 年 11 月 ›」翻页（长按月份回到本月），下面是摘要卡（本月工资估 / 工时 / 平均时薪 / 加班时长，一行「默认正常时薪 ¥16.00 · 默认加班时薪 ¥24.00 · 发薪日 10 号」，工资大于 0 时右下出现「记到账本」按钮），再往下是按日归组的班次列表（组头写「11 月 14 日 周六」+ 当日工时；新记录行内写「正常 8 小时 + 加班 2 小时」与两段时薪，旧记录若有时刻仍显示「08:00 – 18:00」）。页脚一句「共 N 天 · M 个班 · 工资 = 正常工时 × 正常时薪 + 加班工时 × 加班时薪，两段分别按分取整」。
- **班次弹层**：日期、正常工时（小时）、加班工时（小时）、正常时薪、加班时薪、备注，顶部实时预览「10 小时 · ¥172.00」。新建默认 8 小时正常、0 小时加班、正常 16 元、加班 24 元；编辑旧班次时按旧工时和旧时薪填回小时字段，保存后新记录不再带上下班时刻；左下「删除」仍在。
- **设置弹层**：默认正常时薪、默认加班时薪、发薪日（1 / 5 / 10 / 15 / 20 / 25 / 30）。三个模块里只有这里有全局设置，专注的设置在专注页自己的设置弹层里，体重与训练这版没有全局设置项。
- **存储**：`work_data_v1` 一个键，班次上限 5000 条（超出淘汰最旧的），设置与班次同包；id 由时间戳 + 进程内自增序号拼成，避免同一微秒内连记两条撞号。

### 学习专注

- **一条记录只有四个字段**：`FocusSession{id, startedAt, minutes, subject, note}`，`subject` 是 `code / math / english / major / other`（编程 / 数学 / 英语 / 专业课 / 其他）。`note` 只在提前结束时写「提前结束」，正常跑满不写。
- **计时口径**：圆环里的大号数字是剩余时间（`24:51`），环形进度按「已专注 / 计划时长」画；预设 15 / 25 / 45 / 60 分钟（`FocusSettings.defaultMinutes` 默认 25），中途可以换预设，换完当前这轮按新计划重算进度、已走的分钟不丢。`Timer.periodic` 每秒扣 1，**只有满整分钟才落记录**（提前按结束记下时向下取整，剩 40 秒就算 0 分钟、提示「不足 1 分钟不记」），所以不会出现 0 分钟记录刷屏。
- **计时器状态不持久化**：只持久化已完成的 `FocusSession` 与设置，正在跑的倒计时在进程里，退出页面即作废——故意如此，避免「关掉 App 三天后回来发现还剩 12 分钟」这种假数据。（此口径已在 build31 推翻：改成绝对截止时刻 + 原生闹钟，见下文「专注后台计时 + 一轮结束提醒」。）
- **页面**：顶部圆环 + 状态文案（未开始「25 分钟一轮」/ 计时中「专注中 · 编程」/ 暂停「已暂停」），下面是预设 chips、科目 chips、开始 / 继续 / 暂停 / 结束并记下（暂停态才出现「结束并记下」，未开始只有一个「开始」），再下面是「今日 / 本周 / 连续」三格 + 今日目标进度条（默认 120 分钟）+ 近 7 天柱状（每根柱子 32 高上限，防止小屏溢出）+ 「最近记录」列表（`HH:mm 科目 N 分钟`，右侧 × 删除，二次确认）。本周按周一起算，连续天数是「从今天往回数、哪天有记录就 +1、断一天就停」。
- **设置弹层**：默认时长、休息时长、每日目标。

### 体重与训练

- **体重**：`WeightRecord{id, day, tenthKg, note}`，当天只保留最后一条（`FitEngine.byDayDesc` 按日去重），摘要卡的「当前体重」是最新一条，「较上次」是最新与再上一条的差（同一天的旧值不算一次），「最近 8 次平均」取最近 8 条。列表每条右侧显示与前一条的差值（`-0.5 kg`），点 × 删除。折线是自绘的 `_WeightSpark`（30 天、按日取点、不依赖图表库），只有一条记录时显示一行提示「再记一次就能看到趋势线（近 30 天）」而不是画一条直线。
- **训练**：`WorkoutRecord{id, day, name, sets, reps, weightTenthKg, minutes, note}`，容量 `sets × reps × weight`（自重动作重量留 0，容量就是 0，页面照实显示）。弹层里「常用动作」六个 chip（深蹲 / 卧推 / 硬拉 / 引体 / 跑步 / 拉伸）只负责把名字填进「动作名」输入框，不做强制分类；校验只有一条——「组数」和「时长」至少填一个（跑步这类只填时长，力量只填组数次数），两个都空就不让保存。
- **训练页**：顶部四格「本周 N 次 / 总组数 / 总容量 / 时长」（本周同样按周一起），下面是按日分组的训练列表（组头「11 月 14 日 周六」，行内「深蹲 · 5 组 × 5 次 · 60 kg」，右侧该条容量），点行进编辑弹层，弹层里有删除。
- **存储**：`fit_data_v1` 一个键，体重与训练各上限 5000 条。

### 测试与新包

- 新增三个测试文件共 43 项：`test/work_test.dart` 15 项（跨零点 / 同刻 0 分钟 / 休息超长按 0 / 加班倍率 / 平均时薪 / 按月筛选 / 记到账本的分类与日期与标签去重 / 设置落盘 / 页面记班次到摘要与列表 / 删除）、`test/focus_test.dart` 16 项（今日本周连续 / 周一起算与跨周边界 / 科目分布 / 近 7 天 / 不足 1 分钟不记 / 提前结束备注 / 设置落盘 / 页面开始暂停结束到统计与柱状 / 强杀重进记录仍在）、`test/fit_test.dart` 12 项（当天取最后一条 / 较上次与均值 / 30 天序列 / 本周四格 / 容量 / 组数与时长校验 / 页面记体重到摘要与折线 / 训练按日分组）。
- 全量 `flutter test` 从 build28 的 332 项涨到 **375 项**，全部通过；`flutter analyze` 0 issue。

### 验收中发现并修掉的两个问题（都在源码里改了，也都在端上复验过）

1. **摘要卡的孤字**：摘要卡原来把「默认时薪 ¥16.00 · 加班 150% · 发薪日 10 号」和右侧的「记到账本」按钮放在同一行 `Row`，按钮一挤，设置行被压到行尾只剩一个「号」字单独换行。改成设置行独占整行（`Expanded` 内可换行），按钮另起一行 `Align` 右对齐。
2. **写完账本按钮不变**：工时会写 `LedgerStore`，但工时页只监听 `WorkStore`，账本写入不会触发本页重建，表现为「toast 弹了已记到账本，按钮还写着记到账本」。写入后补一次 `setState(() {})`，按钮立刻变成「已记到账本」。

### 端上验收记录（build29 包，emulator-5554）

- **工时**：默认 08:00–18:00 休 60 → 预览「9 小时 · ¥144.00」；保存后摘要 ¥144.00 / 9 小时 / ¥16.00 每小时 / 1 个班，列表行「08:00 – 18:00 · 9 小时 · 休 60 分 · ¥16.00/小时」，页脚「共 1 天 · 1 个班」。点「记到账本」→ 确认框文案与摘要一致 → 确认后记账页收入 240.30 → 384.30、结余 189.06，11 月 10 日出现「工资 +¥144.00 / 银行卡 / 2026 年 11 月工时工资 · 1 个班 · 9 小时 / 标签 工时工资、work:2026-11」；返回工时页按钮变「已记到账本」。验收后删除这笔与这个班次，收入回到 240.30、结余 45.06，工时页回到「¥0.00 / 0 个班 / 这个月还没记班次」空态。
- **学习专注**：25:00 起跑 → 8 秒后 24:51 且环形进度出现 → 暂停 → 换科目「编程」→ 继续 → 再暂停在 23:31（累计 89 秒）→ 结束并记下 → 今日 1 分钟 / 本周 1 分钟 / 连续 1 天 / 目标「1 分钟 / 2 小时」/ 近 7 天柱状 14 号柱出现 / 最近记录「00:06 编程 1 分钟」。强杀重启后记录仍在；随后删除，回到 0 分钟、0 天。
- **体重与训练**：空态「还没记过体重 / 点右上角「+」记一条…」→ 记 60.5 kg 后「当前体重 60.5 kg / 最近 8 次平均 60.5 kg / 11 月 14 日 60.5 kg」；再手工把日期改到 11 月 10 日记 61.0 kg，于是出现「较上次 -0.5 kg」、折线两点、11 月 14 日行带「-0.5 kg」、平均变 60.7 kg。训练段记一条深蹲 5 组 × 5 次 @60 kg → 本周 1 次 / 5 组 / 总容量 1500 kg / 0 分，列表「11 月 14 日 周六 · 深蹲 5 组 × 5 次 · 60 kg · 1500 kg」。验收后两条体重与这条训练都删掉，训练页回到「0 次 / 0 组 / 0 kg / 0 分 + 还没记过训练」。
- 顺手确认：设备系统时区是 GMT、状态栏 12 小时制，所以「最近记录 00:06」不是 bug（设备真实时间就是 00:06，状态栏显示的是 12:09 AM）。

### 本版没做（明确说明，不是漏了）

- **三个模块都没挂备份 / 恢复入口**：三个 store 层都已经实现 `backupJson()` / `restoreFromJson()`，但页面里还没有按钮。记账那套「导出 JSON 走分享」的口径要不要复制到这三个模块，等你定；不做的话数据只在本机，卸载即丢。
- **工时没有账户选择**：记到账本固定「分类工资 + 日期取发薪日 + 优先银行卡」，页面没给「记到哪个账户 / 改成记到今天」的选项。要改的话再加一行设置即可。
- **专注计时器不跨进程**：退出页面即作废，没做后台计时与通知，也没做「番茄结束响一声」。（build31 已补：后台计时 + 原生闹钟 + 结束通知，见下文对应章节。）
- **体重目标 / 身高没暴露到页面**：`FitSettings` 里的 `goalTenthKg` / `heightCm` 字段留着没用上，页面没有目标线与 BMI。

<a id="sec-19"></a>
## 三模块备份 / 恢复 + 记到账本可选账户与日期（build30）

build29 把三个新模块做完，但它们的数据只在本机，卸载即丢——这是唯一「不做就可能真丢数据」的缺口。build30 只做两件事：给工时 / 专注 / 体重与训练接上备份恢复，把工时「记到账本」从写死的「工资 + 发薪日 + 优先银行卡」改成可挑账户与日期。专注的后台计时与番茄结束提醒要动原生闹钟通道，留到下一版。

```
lib/widgets/module_backup.dart     # 三个模块共用的备份外壳、导出/恢复流程、顶栏按钮
```

### 备份文件长什么样

导出口径与记账完全一致：`TransferService.shareTreeJson` 把 JSON 落到 `cache/exports/`，再拉起系统分享面板，用户自己选保存位置或发送。文件名 `寻烬-<模块名>备份-YYYYMMDD-HHmm.json`（例：`寻烬-工时与工资备份-20261114-0047.json`，时间取设备本地时间）。

store 层本来就有 `backupJson()` / `restoreFromJson()`（只认自己那份数据），所以外层由 `ModuleBackup.encode` 补一层抬头，文件结构是：

```json
{
  "app": "寻烬工具箱",
  "kind": "work-backup",
  "module": "工时与工资",
  "version": 1,
  "exportedAt": "2026-11-14T00:47:00.000",
  "data": { "v": 1, "shifts": [...], "settings": {...} }
}
```

`kind` 三个值：`work-backup` / `focus-backup` / `fit-backup`。恢复时 `ModuleBackup.decode` 按 `kind` 校验，只把 `data` 段交给 store：

- `kind` 对得上 → 返回 `data` 段；
- `kind` 是别的模块 → 抛「这个备份属于「工时与工资」，不是「学习专注」的」（恢复后不看内容也能一眼看出选错了文件）；
- 没有 `kind`（有人直接把 store 的 JSON 存成了文件）→ 按字段判断（`shifts` / `sessions` / `weights|workouts`），对得上就整份收下，对不上报「这个文件里没有「X」的数据」；
- 不是 JSON 对象 → 报结构错误，不会漏到 `jsonDecode` 外面变成红屏。

### 恢复流程（四步都有拦截）

1. 顶栏最左边那个「数据备份」图标（`Icons.inventory_2_outlined`，key `module_backup`，三个模块同一个位置）→ 弹层「<模块名> · 数据备份」：两行「导出 JSON 备份」「从文件恢复」，底部一行隐私提示（数据只在本机、卸载即清空、JSON 是明文含备注）。
2. 选「从文件恢复」→ 系统文件选择器（`TransferService.pickTreeFile`，读文本；JSON 走这条没问题，xlsx 才必须走 `pickDocument`）。
3. 解码成功后弹二次确认，写明**当前有多少数据**（工时「1 个班次」/ 专注「12 条专注记录」/ 体重「3 条称重 · 2 条训练」）、「会被整体替换，恢复后不能撤销」、「建议先把当前数据导出一份」。
4. 确认后调 store 的 `restoreFromJson`，页面 `setState` 重建，toast「已恢复：<模块名>」。任何一步失败都只 toast，不写半份数据。

### 工时「记到账本」改成可选

原来固定「分类工资 + 日期取发薪日 10 号 + 账户优先银行卡」，主用微信的人记第一笔就得回记账里手改。现在点「记到账本」先弹一个选择框：

- **记到哪个账户**：一排账户 chip（现金 / 微信 / 支付宝 / 银行卡 / 招商银行储蓄卡(4617)…，key `work_ledger_acc_<账户id>`），默认仍是 `acc_bank`（银行卡），没有银行卡就第一个账户；账本里一个账户都没有时不弹框，直接提示「先去记账里加一个」。
- **记在哪一天**：两个 chip ——「发薪日 N 号」（`work_ledger_date_payday`，默认选中，日期取本月发薪日并对当月天数做 clamp，2 月 30 号不会出现）与「今天 M 月 D 日」（`work_ledger_date_today`）。选跨月日期时按你选的那天写。
- 其余不变：分类 `cat_salary`、时间 00:00、备注「2026 年 11 月工时工资 · 1 个班 · 9 小时」、标签 `['工时工资', 'work:2026-11']`。去重仍按 `work:YYYY-MM` 这个标签，所以同一个月不管选哪个账户、哪天，第二次点都是「已记到账本」。

### 测试与新包

- 新增 `test/module_backup_test.dart` 8 项：抬头字段齐全且 `data` 是原结构；同模块恢复取出 `data` 段；跨模块被挡且报归属；兼容裸 store JSON（工时认 `shifts`、专注拿工时文件被挡）；非 JSON 对象报结构错误；三个模块各自「导出外壳 → 清空 → 恢复」往返（工时班次与设置、专注记录与科目、体重与训练两类记录）。
- `test/work_test.dart` 加 1 项：页面点「记到账本」出现账户与日期两组 chip，选「今天」后写入的流水账户是银行卡、分类工资、日期就是今天、带 `工时工资` 标签、按钮变「已记到账本」。
- 全量 `flutter test` 从 build29 的 375 项涨到 **384 项**，全部通过；`flutter analyze` 0 issue。

### 端上验收记录（build30 包，emulator-5554）

- **导出**：工时页顶栏「数据备份」→ 弹层 → 「导出 JSON 备份」→ 系统分享面板出现，文件名片 `寻烬-工时与工资备份-20261114-0047.json`（设备时区 GMT，所以 00:47）。
- **恢复**：用 PC 造了一份带 1 个班次（11 月 13 日 08:00–18:00 休 60 时薪 16）的 `work-backup-test.json` 推进 `/sdcard/Download/`，在工时页选它恢复：确认框写「当前数据是「还没有班次」」→ 替换后摘要变 ¥144.00 / 9 小时 / 1 个班，列表出现「11 月 13 日 周五 · 08:00 – 18:00 · 9 小时 · 休 60 分 · ¥16.00/小时 · 验收用备份」。
- **跨模块拦截**：在专注页选同一个工时备份文件，toast「这个备份属于「工时与工资」，不是「学习专注」的」，专注数据没被改。
- **记到账本**：工时页点「记到账本」→ 选「微信」+「今天 11 月 14 日」→ 记账页收入 240.30 → 384.30、结余 189.06，11 月 14 日 周六出现「工资 +¥144.00 / 微信 / 2026 年 11 月工时工资 · 1 个班 · 9 小时 / 标签 工时工资、work:2026-11」，工时页按钮变「已记到账本」。
- **还原基线**：删掉那笔工资（收入回 240.30、结余 45.06、微信余额回 -77.56）与那个班次（工时回 ¥0.00 / 0 个班 / 空态），专注 / 体重 / 训练本轮没写入，仍是 0；模拟器里的测试 JSON 也删了。

### 本版没做（明确说明，不是漏了）

- **专注还是不能后台计时**：退出页面即作废，没有「番茄结束响一声 / 弹通知」。要接原生 `AlarmManager` + 通知渠道（可复用倒计时 / 待办的通道写法），工作量是这一版两件事之外最大的一块，排在下一版。（build31 已做完，见下一节。）
- **支付宝导入**：样本还没拿到，导入链路早就在（`pickDocument` + 表格解析 + 映射 + 去重），样本到位后单独接一次，不和新模块混一个包。
- **体重目标 / 身高**：`FitSettings` 的 `goalTenthKg` / `heightCm` 字段仍未暴露到页面，没有目标线与 BMI。

<a id="sec-20"></a>
## 专注后台计时 + 一轮结束提醒（build31）

build29 当时刻意不持久化计时器状态（「计时器活在页面里，中途杀进程就当没发生」），代价是退出页面这一轮就没了，更不会有番茄结束的提示。build31 把这个口径改掉：改成**持久化绝对结束时间 + 原生闹钟**，前台照常每秒走表，跨后台、锁屏、进程被杀都按真实时间续上或补记。

```
lib/focus/models/focus_models.dart   # 新增 FocusRun（这一轮的现场）+ 可替换时钟 focusNow
lib/focus/data/focus_run_store.dart  # 这一轮单独一个键：focus_run_v1
lib/focus/services/focus_native.dart # 原生桥：排闹钟 / 撤闹钟 / 测试提醒，移植后可整体替换
lib/focus/pages/focus_page.dart      # 对账、生命周期回前台重算、设置里的测试提醒
android/.../FocusAlarms.kt           # 原生闹钟 + 通知渠道 + 两个 receiver
```

### 这一轮怎么记（FocusRun）

一条 `FocusRun` 只有六个字段：科目、这一轮多少分钟、第一次点开始的时刻、剩余秒数、是否在跑、以及**绝对截止时刻**。

- 点「开始」：`deadline = 现在 + 剩余秒数`，连同 `running=true` 一起落盘，然后才去排原生闹钟。暂停时没有 deadline，只剩剩余秒数。
- 前台每秒只是把表盘减 1 秒（和 build29 的显示行为一致）；**不靠扣秒数跨后台**——退到后台/锁屏那段时间，回前台时用 `deadline - now` 重新对齐表盘，所以后台待多久，表盘就少多久。
- 进页面（`_bootstrap`）和回前台（`didChangeAppLifecycleState`）都做一次对账：
  - 还在跑且 deadline 在未来 → 接着倒数；
  - 已经过点 → **直接补记一整轮**（`minutes = plannedMinutes`），清掉现场，toast「上一轮在后台跑完了，已记下 …」；
  - 暂停过 → 恢复成「剩余 N 分、继续 / 结束并记下」的暂停态。
- 结束（点「结束并记下」或表盘归零）：满整分钟才落一条 `FocusSession`，提前结束仍标「提前结束」，不足 1 分钟不记（沿用 build29 口径）。
- 这一轮的现场放在**独立键 `focus_run_v1`，不进 `backupJson`**：恢复别人的备份不会顶掉你手上正在跑的计时，清空记录也不会把计时一起清掉。

### 原生提醒

`FocusAlarms.kt` 完全照便签/倒计时那套写，但 prefs、渠道、action、id 全部独立，互不影响：

- prefs `focus_prefs` 只放一份 `run`（`endAt` / `title` / `body`）；同一时刻只会有一轮在跑，所以只排一条闹钟，`ALARM_ID = 920000001`。
- 渠道 `focus_timer`，名称「番茄结束提醒」，`IMPORTANCE_HIGH` + 震动（和待办提醒同一档，不额外静默）。
- `schedule` 用 `setExactAndAllowWhileIdle`（RTC_WAKEUP），精确闹钟被系统关掉时退化成 `set`；`cancel` 用 `FLAG_NO_CREATE` 取回再撤，并把 prefs 里的 run 抹掉。
- 到点由 `FocusAlarmReceiver` 直接弹通知（不依赖 Flutter 进程）：标题「这一轮专注到点了」，正文「编程 · 25 分钟已经跑完，回来把它记下」，`BigTextStyle` + 新图标 `ic_focus_notify`（表盘），点通知打开应用。
- 开机 / 应用更新由 `FocusBootReceiver` 重挂：`endAt` 还在未来就重排；已经过点但在 12 小时内 → 直接补一条「已经到点了」；更早的直接清掉。
- `MainActivity` 新开通道 `com.example.studyapp/focus`：`schedule` / `cancel` / `testReminder` / `diagnose` / `hasNotificationPermission` / `requestNotificationPermission`（复用 2004 那套申请流程）/ `openNotificationSettings`。清单里加两条 `android:exported="false"` 的 receiver（alarm + boot），权限沿用已有的 `POST_NOTIFICATIONS` / `SCHEDULE_EXACT_ALARM` / `USE_EXACT_ALARM` / `RECEIVE_BOOT_COMPLETED` / `VIBRATE`，没有新增任何权限。

### 设置里多一行自检

专注设置弹层新增「结束提醒」分组，一行「试一下结束提醒」：有通知权限就立刻发一条和到点一模一样的通知（正文带「这是测试提醒，不是真到点」），没权限就先弹权限申请、再不济跳系统通知设置。这一行是给你排查「闹钟排上了但通知没弹」用的，和记账/便签里的测试提醒同一个口径。

### 测试与新包

- `test/focus_test.dart` 从 16 项涨到 23 项，新增 7 项：
  - `FocusRun` 按 deadline 算剩余、过点归零、暂停不留 deadline、继续按剩余重排；
  - JSON 往返（跑着却没有截止时刻按坏数据丢掉）；
  - 这一轮单独落盘、`backupJson` 里不含它、清空只清它；
  - 界面：点开始落盘并**按绝对结束时刻排原生闹钟**、暂停就撤销；锁屏期间跑完进页面补记整轮并清现场；设置里的「试一下结束提醒」走原生通道。
- 界面测试用可替换时钟 `focusNow`（接到 `tester.binding.clock`），所以 `pump(65 秒)` 就是真过 65 秒——前台扣秒与跨后台对齐两条路径都能在测试里跑，不依赖等真实时间。
- 全量 `flutter test` 从 build30 的 384 项涨到 **391 项**，全过；`flutter analyze` 0 issue。
- 包体 71,781,847 B（68.5 MB），比 build30 的 71,617,231 B 多 **164,616 B**：新增一个 Kotlin 文件（含两个 receiver）、新通知图标、可替换时钟与这一轮的存储、设置里那一行。

### 端上验收记录（build31 包，emulator-5554）

- **通知链路**：专注设置 →「试一下结束提醒」→ 通知栏出现「寻烬工具箱 · 这一轮专注到点了 / 编程 · 25 分钟已经跑完，回来把它记下（这是测试提醒，不是真到点）」；`dumpsys notification` 里 `channel=focus_timer`、`mName='番茄结束提醒'`、`importance=4`，图标与标题都对。
- **闹钟真排上了**：开始一轮 15 分钟后 `dumpsys alarm` 出现 `type=RTC_WAKEUP tag=*walarm*:com.example.studyapp.FOCUS_ALARM`，状态栏同时出现闹钟图标。
- **后台计时不靠进程**：14:57 时按 Home → 后台放 75 秒 → `am force-stop` 强杀 → 重开进专注页，表盘 **13:11**（按真实时间恰好少了 106 秒，含强杀与重开耗时），仍然是「专注中 · 编程」，按钮是「暂停」。这一条直接证明了：计时不是靠页面里的 `Timer` 活着。
- **暂停态也能跨进程**：点暂停 → 强杀 → 重开，表盘停在 **14:58**，按钮是「继续 / 结束并记下」，不是从 15:00 重新开始。
- **结束与撤销**：继续点「继续」再「结束并记下」，记下 2 分钟（列表 01:13 · 编程 · 2 分钟），删掉后今日/本周/连续回到 0/0/0；`dumpsys alarm` 里两条 `Reason=alarm_cancelled / pi_cancelled` 记录，没有 pending 的 FOCUS_ALARM。
- **不足 1 分钟不记**：暂停后立刻结束 → toast「不足 1 分钟，这次不记」，表盘回 15:00，没有新记录。

### 这一版明确没做

- **跑完自动进休息段**：`breakMinutes` 仍然只作「休息多久」的提示，不自动开下一段。（build32 已做：跑满一轮自动切休息，但只跑一段、不连轴转，见下一节。）
- **提醒声音 / 静音策略自定义**：沿用渠道级别的 `IMPORTANCE_HIGH` + 震动，没有单独的铃声开关。（build32 已做：新增「提醒只震动」静默渠道，见下一节。）
- **点通知回到专注页**：现在打开应用是首页，不直接跳到专注页（倒计时/待办的同类通知也是这样）。（build32 已做：结束通知带 `route_focus`，见下一节。）
- **支付宝导入**：样本还没拿到，继续等；链路本身早已就绪。

<a id="sec-21"></a>
## 番茄休息段 + 两档提醒 + 通知直达（build32）

build31 交付后，番茄这条线的设计权交到助手手上，定下的四条口径就是这一版的全部范围：**跑满一轮自动进休息段、但只跑一段不连轴转；休息不计进统计；提醒分「响铃 + 震动」与「仅震动」两档；点结束通知直接落到专注页**。倒计时 / 待办的通知保持原样，没跟着改。

```
lib/focus/models/focus_models.dart   # FocusRunKind（focus / rest）、kind 字段与 JSON 键 k、设置加 autoBreak / vibrateOnly
lib/focus/services/focus_native.dart # schedule / testReminder 多一个 vibrateOnly；新增 takePendingOpen / listenOpenFocus
lib/focus/pages/focus_page.dart      # _startBreak / _endBreak、ticker 分流、休息态卡片、设置里两行开关
lib/focus/focus_router.dart          # openFromRoot：没有 BuildContext 的通知入口也能压 /focus
lib/main.dart                        # 首帧取 pendingOpen、常驻监听 openFocus
android/.../FocusAlarms.kt           # 双渠道（响铃 / 仅震动）、silent 贯穿全链路、route_focus
android/.../MainActivity.kt          # onNewIntent 先处理路由、takePendingOpen、schedule 读 vibrateOnly
```

### 休息段怎么跑

- 休息段也是一条 `FocusRun`，只是 `kind = FocusRunKind.rest`：同样落盘、同样有绝对截止时刻，进程被杀回来接着数。**Dart 的 `break` 是保留字**，枚举值只能叫 `rest`（第一版写成 `break`，`flutter analyze` 直接报 13 个语法错）。
- 触发点只有两个：表盘归零跑满一轮（`_finish` 里 `completed == true`）、后台补记一整轮（`_settleEndedRun`）。中途按「结束并记下」不进休息——口径是「跑完」，不是「结束」。
- 进休息：按设置里的 `breakMinutes`（默认 5 分钟）造一条 rest run 落盘，排一条同通道的原生闹钟（标题「休息结束了」，正文「休息 N 分钟结束，回来开始下一轮」），表盘切成休息倒计时。
- 休息态卡片：进度环换绿色，隐藏预设与科目的 chips，状态行写「休息中 · 不计入统计」（key `focus_status`），说明行写「休息不算进专注统计，想继续就直接开始下一轮」，下面一个整宽按钮「跳过休息」（key `focus_skip_break`）；「开始 / 暂停 / 换预设 / 换科目」在休息段里一律不响应。
- 休息到点（前台归零或回前台对账发现过点）→ `_endBreak`：清掉现场、撤销闹钟、表盘回到 `defaultMinutes`、toast「休息结束了，可以开始下一轮」。**永远停在这里等你点开始，不自动开下一轮**。
- 设置里新增「跑完自动进入休息」开关（`autoBreak`，默认开）与「提醒只震动、不响铃」开关（`vibrateOnly`，默认关），JSON 键 `ab` / `vo`。`fromJson` 对缺键取默认，所以 build31 的备份恢复回来仍然是「自动休息开、响铃」。
- 休息段不写 `FocusSession`，因此今日 / 本周 / 连续 / 近 7 天 / 科目占比都不受影响；它也不进 `backupJson`（和这一轮的现场同一个键 `focus_run_v1`）。

### 两档提醒（原生）

- `FocusAlarms.kt` 一次建两个渠道：
  - `focus_timer`「番茄结束提醒」：`IMPORTANCE_HIGH` + 默认通知铃声 + 震动（build31 原样）；
  - `focus_timer_silent`「番茄结束提醒（仅震动）」：`IMPORTANCE_DEFAULT`、`setSound(null, null)`、`enableVibration(true)`——不响铃，震动照常。
- `silent` 这个布尔沿着 `pendingIntent` / `schedule` / `notifyNow` / `FocusAlarmReceiver` / `restoreAfterBoot` 一路传下去，prefs 的 JSON 里也存一份，所以重启、开机重挂之后仍然是同一档。
- `diagnose` 里多返回 `silent` 与 `silentChannelExists`，排查「开了只震动但还是响」时先看这两个值。

### 点通知直达专注页

- `notifyNow` 的内容 Intent 多带一个 `route_focus=true`，并加 `NEW_TASK | CLEAR_TOP`（`MainActivity` 是 `singleTop`，能走到 `onNewIntent`）。
- `MainActivity`：`onCreate` 读 `intent.getBooleanExtra("route_focus") || getStringExtra("route") == "focus"`；`onNewIntent` **先处理路由再处理快捷方式**（build31 的写法开头就 `?: return`，会把 route 吞掉）。应用还没建好通道时先把「要不要跳」记在 `pendingFocusOpen`，等 Dart 侧就绪由 `takePendingOpen` 取走——取一次即清，冷启动不会反复跳。
- Dart 侧：`FocusNative.listenOpenFocus(() => FocusRouter.openFromRoot(appNavigatorKey))` 处理热启动；首帧回调里取完快捷方式后再 `takePendingOpen()`，处理冷启动。`openFromRoot` 用根 Navigator 压 `/focus`，所以不需要页面 context。
- 倒计时 / 待办的通知没加这个 extra，行为不变。

### 测试与新包

- `test/focus_test.dart` 从 23 项涨到 **25 项**，新增「番茄休息段与提醒口径」一组 6 项：
  - 设置两项开关落盘、旧备份缺键时默认 `autoBreak=true` / `vibrateOnly=false`；
  - 跑满一轮自动进休息（记 15 分钟、`titles` 含「休息结束了」、落盘的 rest run 是 5 分钟且 deadline 与排的闹钟一致、点「跳过休息」回 25:00 且撤了不止一次闹钟）；
  - 提前「结束并记下」不进休息（note「提前结束」、没有跳过按钮、现场为空）；
  - 关掉 `autoBreak` 跑满也只停在一轮结束；
  - 休息段在后台过点：回来直接回到可开始、不记记录、现场已清；
  - 打开「只震动」后测试提醒带 `vibrateOnly=true`；build31 那条「测试提醒走原生通道」并入同一组保留。
- 顺带改了两条旧用例：`schedule` / `testReminder` 的 stub 补上 `bool? vibrateOnly`；「锁屏期间跑完」这条的断言从「现场为空」改成「补记后自动进休息段（`current!.isBreak`）」，因为 `autoBreak` 默认开，补记完会立刻排一段休息——这是新口径，不是回归。
- 全量 `flutter test` 从 build31 的 391 项涨到 **397 项**，全过；`flutter analyze` 0 issue。
- 包体 71,781,847 B（68.5 MB），与 build31 恰好同字节数；SHA256 `2AD460A5CABFD2EF075F51AFD909D0695062062211A70E6620C2EF5646FCB704`（build31 是 `9D0A21CB…3B0D`，两者不是同一份文件）。

### 端上验收记录（build32 包，emulator-5554）

- **两个开关真的落盘**：设置弹层里出现「提醒与休息」分组两行；打开「提醒只震动、不响铃」→ 保存 → 再开弹层仍是勾选态；之后关回去保存，再开也回到未勾选。默认「跑完自动进入休息」是开的。
- **静默渠道真的静默**（只震动开启后点「试一下结束提醒」）：`dumpsys notification` 里 `channel=focus_timer_silent`、`mName='番茄结束提醒（仅震动）'`、`mImportance=3`、`mSound=null`、`mVibrationEnabled=true`，通知本身 `sound=null`；同一次 dump 里 `focus_timer` 仍是 `importance=4` + 系统铃声，两条渠道并存、互不影响。
- **跑满自动进休息**：01:47 开一轮 15 分钟（编程），02:02 到点后页面自己切成休息：表盘 03:56、绿环、预设与科目 chips 全部隐藏、状态「休息中 · 不计入统计」、一个整宽「跳过休息」；同一时刻的通知是「这一轮专注到点了 / 编程 · 15 分钟已经跑完，回来把它记下」，走的正是静默渠道（`channel=focus_timer_silent`）。
- **休息不计统计**：休息段里「今日 15 分钟 / 本周 15 分钟 / 连续 1 天」，5 分钟休息跑完仍是 15 分钟，没有多记。
- **休息结束自己通知并归位**：02:07 静默渠道再弹一条「休息结束了 / 休息 5 分钟结束，回来开始下一轮」，页面同时回到 25:00 的可开始状态，**没有自动开下一轮**。
- **点通知直达专注页**：先按 Home 回桌面，再点这条休息通知 → 直接落在「学习专注」页（不是首页）。冷启动也验了：`am force-stop` 后 `am start -n com.example.studyapp/.MainActivity --ez route_focus true`，首屏就是专注页；应用在后台时带同样的 extra 唤起，也落在专注页。
- **清理回基线**：删掉那条 15 分钟记录 → 今日/本周/连续回 0/0/0、最近记录空；`dumpsys alarm` 里没有 pending 的 `FOCUS_ALARM`（只剩 stats 里的历史计数），通知栏已清空。

### 这一版明确没做

- **休息段不自动接下一轮**：休息结束就停在「可以开始」，不替你点开始——口径就是「不连轴转」。
- **休息时长只有 5 / 10 / 15 三档**：没有长休息、没有每 N 轮换长休息的规则。
- **休息段不能中途改时长**：休息开始就按当时的 `breakMinutes` 定死，跳过即结束。
- **支付宝导入**：样本还没拿到，继续等；链路本身早已就绪。

<a id="sec-22"></a>
## 全局搜索 + 今日复盘（build33）

build32 交付后按「横切能力」排的下一版：**一个入口能搜到八个模块的内容，一个 Tab 能看见今天所有模块干了什么**。这一版不碰任何模块的数据模型与写入逻辑，只读它们的 store；首页八张卡、认知树、记账、三个新模块、倒计时、便签的页面都没改。

```
lib/search/search_models.dart    # 模块枚举、索引条目、今日条目与快照
lib/search/search_service.dart   # 索引收集、分词匹配、今日汇总与时间线
lib/search/search_page.dart      # 搜索页（输入即筛 + 详情弹层 + 打开模块）
lib/search/today_page.dart       # 今日复盘（接管原来空着的「记录」Tab）
lib/pages/home_page.dart         # 标题栏加一个 44×44 搜索按钮
lib/pages/main_page.dart         # IndexedStack 第二格由 _BlankPage 换成 TodayPage
test/search_test.dart            # 9 项：索引 / 匹配 / 今日口径 / 两个页面的 widget
```

### 搜索：索引哪些、怎么命中

- **索引范围**（`SearchService.collect()`，每次进页面重建，几千条量级重建比维护增量索引省事）：
  - 认知树：递归走所有树，文件夹只索引标题，文件把 `NoteDoc.fromContent(...).toPlainText()` 抽成纯文本再进正文（`#xunji:doc:2:` 序列化串不会原样出现在结果里）；
  - 极简便签：展示标题用 `displayTitle`，正文用 `text`，待办额外带「已完成 / 未完成」；回收站里的不索引；
  - 记账：**所有账本**的流水（不止当前账本），标题优先备注，没备注用分类名或「转账」；正文拼分类、标签、备注；meta 带账本名、收支方向、金额与时间；
  - 学习专注：科目 + 分钟作标题，备注进正文；
  - 工时与工资：有备注用备注，没备注用「正常 / 加班 · X 小时」；正文参与匹配，meta 带日期、时段、工资；
  - 体重与训练：体重「60.4 kg」、动作名，备注与组次重量进正文；
  - 倒计时与纪念日：标题、备注、目标日期；归档项也索引，meta 里标「已归档」；
  - 计算器：这一版没有文本型历史可搜，芯片显示 0 条（枚举位留着，详情弹层里的「打开计算器」仍是通的）。
- **匹配规则**：空格分词、全部词都要命中（标题 + 正文 + meta + 模块名一起看），大小写不敏感；标题命中的整组排在正文命中之前，同档按时间新→旧。结果超过 120 条时只渲染前 120 条，顶部写明「找到 N 条，先显示前 120 条」。
- **空查询不搜**：显示「已索引 N 条」与八个模块各多少条，顺带列出可以搜什么。
- **结果详情**：点一行弹 `showAppSheet`，展示模块名、标题、meta 与完整正文（可选中复制），底部一个「打开 XXX」；跳转复用各模块自己的 Router（认知树没有 Router，直接压 `CognitionTreePage`），记账仍会先判断是否要解锁。
- **入口**：首页标题栏右侧、主题按钮左边一个 44×44 搜索图标（key `home_search`），压 `/search`。

### 今日复盘：接管「记录」Tab

- 原来第二个 Tab 是 `_BlankPage()`（一直空着），这一版换成 `TodayPage`：标题「今天」+「11 月 14 日 · 各模块干了什么」，右上角还有一个搜索图标（key `today_search`）。
- 顶部 2×2 汇总：专注分钟、支出、工时、训练组数；下一行补收入 / 结余、当天工钱、体重、待办「完成 / 未完成」。四条数值都直接取各模块字段：专注分钟是当天 `FocusSession` 的合计（休息段不写 session，天然不计）、支出收入只算当前账本（与记账页同口径）、工时用 `WorkEngine.minutesOf`、训练按动作条数累加组数。
- 流水口径：
  - 专注：当天开始的轮次，时间取 `startedAt`；
  - 记账：当天流水，收入行标绿，金额带 +/−；
  - 工时：当天班次，时间取「上班那天 + 上班时刻」，右侧给当天工钱；
  - 体重 / 训练：当天称重与动作，时间取日期零点；
  - 便签：当天写的随手记 / 日记、当天完成的待办（标绿）、截止到今天及以前还没完成的待办；
  - 倒计时：目标日正好是今天的未归档项，标「今天到点 / 今天是纪念日」。
- 时间线按时间正序排；点任意一行复用同一个详情弹层，能直接跳去对应模块。
- 页面常驻在 IndexedStack 里，合并监听便签 / 记账 / 专注 / 工时 / 健身 / 倒计时六个 `ChangeNotifier`，记完一笔回到这一页数字就会变；认知树不是 Notifier，所以树的改动要重进页面或下次冷启动才反映到搜索与流水（这一版没为它加重建钩子）。
- 底部写清口径脚注：「专注只算今天开始的轮次，休息段不计；账目按当前账本；工时按班次日期；训练按动作条数累计组数」。

### 测试与新包

- 新增 `test/search_test.dart` **9 项**：
  - 索引：八个模块的内容都进索引、认知树正文是纯文本而不是序列化串；
  - 匹配：标题命中排正文命中之前、空格分词两词都要中、空关键词不返回、大小写不敏感；
  - 今日：汇总值与各模块口径一致（专注 25 分钟 / 支出 12.50 / 收入 100 / 工时 540 分钟 / 训练 4 组 / 体重 60.4 kg / 完成待办 1 条）、只收当天且时间线正序（昨天那轮不进）、没有记录的一天是空复盘；
  - 页面：搜索页输入「食堂」出现 1 条并能点开详情看到「打开记账」；今日复盘页显示汇总与流水。
- 全量 `flutter test` 从 build32 的 397 项涨到 **406 项**，全过；`flutter analyze` 0 issue。
- 包体 71,929,547 B（68.6 MB），比 build32 的 71,781,847 B 多 147,700 B（四个新 Dart 文件 + 首页与 MainPage 的两处接线，没引任何新依赖）；SHA256 `8911296250AA12EE9D67AFB7F711C4C5A53B6688EDD3FAB04D6B058495D12121`。

### 端上验收记录（build33 包，emulator-5554）

- **首页入口**：标题栏右侧出现搜索图标，与主题按钮同高排在它左边，点进去是「全局搜索」页；返回箭头能回首页。
- **索引规模**：空查询页显示「已索引 564 条」——认知树 25、极简便签 5、记账 531、倒计时与纪念日 3，学习专注 / 工时 / 体重训练 / 计算器都是 0（这三块当时确实没有记录，不是没接上）。
- **关键词检索**：输入 `40` → 「找到 24 条」，结果行带模块标签、备注 / 标签预览与「日常 · 支出 -¥3.00 · 9/29 17:17」这类 meta；中文关键词没在端上验（`adb shell input text` 不能输中文），中文匹配由 widget 测试覆盖。
- **详情与跳转**：点第一条弹出「记账」详情：完整备注、分类其他、账本日常、时间 9 月 29 日 周二 17:17、标签微信账单；点「打开记账」直接落到记账页，11 月概览 195.24 / 240.30 / 45.06 与基线一致。
- **今日复盘**：切到「记录」Tab，标题「今天 / 11 月 14 日 · 各模块干了什么」，2×2 汇总为「0 分钟专注 / ¥0.00 支出 / 0 小时工时 / 0 组训练」，下一行「收入 ¥0.00 · 结余 ¥0.00　待办 完成 0 · 未完成 2」，流水 2 条：07:55 `待办到期：alarmn55`、06:44 `待办到期：Todo+alarm+test`；底部口径脚注正常，玻璃底栏没挡住内容。
- **数据未动**：全程只读，账本 531 笔、11 月支出 195.24 / 收入 240.30 / 结余 45.06、便签与倒计时条数、专注 / 工时 / 健身全为 0，与 build32 验收后基线一致。

### 这一版明确没做

- **不搜二进制与图片**：认知树里的图片块、便签图片不抽 OCR，也不按图片内容搜。
- **不做搜索历史 / 联想**：没有「最近搜过」、没有下拉建议，就是输入框 + 结果。
- **不定位到条目的编辑态**：结果详情是只读的，「打开模块」只到模块首页，不会自动滚动到那一条、也不打开编辑页。
- **今日复盘不做跨天与归档**：只有当天；没有「昨天 / 本周」切换，也不是真正的日记归档。
- **计算器没有历史索引**：它的历史是计算参数，不是文本内容，这一版没接。
- **支付宝导入**：样本还没拿到，继续等；链路本身早已就绪。

<a id="sec-23"></a>
## 错题本（build34）

build33 交付后按「闭环学习」补的第九个模块：**拍下来、遮住答案做一遍、三天后再来一次、一周后会了才算掌握**。这一版不接 OCR、不做题库、不自动判题，也不做 SM-2 参数化算法或每日新题配额；目标是让人能真的把一道错题从「拍进来」走到「标已掌握」。

```
lib/mistake/models/mistake_models.dart      # MistakeItem / MistakeCause / ReviewStage / ReviewLog
lib/mistake/engine/mistake_engine.dart      # 三天 / 一周排期、状态文案、标题建议、周起点
lib/mistake/data/mistake_store.dart         # 单例 store：2000 上限、统计、备份 / 恢复、判题日志
lib/mistake/services/mistake_native.dart    # 原生桥：图片处理、剪贴板、通知、zip
lib/mistake/services/mistake_reminder.dart  # 只排「未掌握 + 未来到期 + 开关开」的闹钟
lib/mistake/services/mistake_storage.dart   # 图片占用、未引用图片清理
lib/mistake/widgets/mistake_image.dart      # 缩略图（按 dpr 算 cacheWidth，缺图有占位）
lib/mistake/pages/mistake_crop_page.dart    # 黑底裁剪页（四角拖动 / 三分网格）
lib/mistake/pages/mistake_edit_page.dart    # 录入 / 编辑（拍照、相册、粘贴、双图、错因）
lib/mistake/pages/mistake_book_page.dart    # 首页：统计、筛选、列表、设置与备份
lib/mistake/pages/mistake_review_page.dart  # 重做：先遮答案，再判「会了 / 还错」
lib/mistake/pages/mistake_stats_page.dart   # 统计：科目 / 错因 / 反复错 / 本周完成率 / 占用
lib/mistake/mistake_router.dart             # /mistake、/mistake/review 与通知直达
test/mistake_test.dart                      # 10 项：排期 / 统计 / 备份
test/mistake_ui_test.dart                   # 5 项：录入 / 复习 / 还错 / 首页卡 / 搜索与今日
android/app/src/main/kotlin/com/example/studyapp/MistakeAlarms.kt
android/app/src/main/kotlin/com/example/studyapp/MainActivity.kt   # 渠道、图片、zip、深链
android/app/src/main/AndroidManifest.xml                            # 两个 receiver
```

### 数据与排期

- `MistakeItem` 的图片字段只存文件名，图片本体在应用私有目录（`filesDir/mistake_images`），备份时再打进 zip；卸载 App 会一起清掉。
- 两道题的门槛：题干图与题干文字至少有一个，答案图与答案文字至少有一个；标题可以空，空则用题干首行（超过 24 字截断加 …），再退到「科目 · 章节」或「科目 · 日期」。科目、章节、标签都可空，科目空着在筛选与统计里归到「未分科目」。
- 录入即排第一次：**三天后的 09:00**（若这个时刻已经过去，就顺延到下一次 09:00）。到点通知标题是「该重做这道错题了」，正文 `科目 · 标题 · M/D`。
- 判题两种：
  - 「还错，三天后再来」→ 退回第一次，`wrongCount + 1`，下次仍是三天后 09:00；
  - 「会了」→ 第一次会了排一周后 09:00；第二次会了进「已掌握」，`nextReviewAt` 清空，不再提醒；
  - 已掌握的题可「重新练一轮」，回到第一次排期。
- 超过 2000 道时淘汰最早录入的那道（连同它的图片由「清理未引用图片」回收）；判题日志也保留 2000 条。
- 列表状态文案：`今天重做` / `已过期 M/D` / `M/D 重做` / `已掌握`；过期的题不会因为没打开 App 消失，留在「待重做」里。

### 录入与图片链路

- 首页第九张卡「错题本」进入；FAB「录入错题」。题干图、答案图两个槽，点开底部弹层三选一：拍一张 / 从相册选 / 粘贴剪贴板；已有图可看大图、重新选、移除。
- 选完先进裁剪页：黑底、四角手柄可拖、整张可挪、三分网格，默认留 6% 边。确认后走原生 `processMistakeImage`：
  - `BitmapFactory` 按目标尺寸采样解码，`androidx.exifinterface` 把方向归一；
  - 按归一化矩形裁剪，长边超过 1600 等比缩到 1600；
  - 透明区域铺白底，JPEG 质量 80 落盘，默认删源文件。
- 端上实测一张 1080×2400 截图裁完落盘 **63.2 KB**，统计页显示「1 张 · 63.2 KB」，与压缩目标一致。
- 剪贴板取图走 `primaryClip` 的 URI，复制成 `raw_clip_*.jpg/png` 再进同一条裁剪链路；只支持带 URI 的图片剪贴板，纯文本不处理。

### 重做页：先遮答案

- 进入时快照当天到期的题，按到期时间升序；顶栏「第 N / M 题 · 先自己写，再翻答案」。
- 题干优先显示图（可点开全屏缩放），有文字再补一行；答案区默认是一块「答案先不看 · 点这里翻开」的遮罩，翻之前答案文字与答案图都不进布局。
- 翻开后显示答案图 / 答案文字与复盘笔记；纯文字题不再渲染空的图片占位（这是端上验收发现后修掉的：之前「只有答案文字」也会画一个「图片缺失」大灰块，把答案文字盖住）。
- 判完立刻进下一题并提示「下次复习：M/D 09:00」；全部做完是完成页「这一轮做完了 / 做了 N 道：会了 X，还错 Y」，可回错题本。

### 统计与备份

- 统计页：题库总数 / 已掌握（含百分比）/ 待重做（含过期）；本周完成率（周一零点起算，判「会了 / 还错」都算一次，会了占比是分子）；科目分布（未填归「未分科目」）；错因四色分布；反复错 Top 8（按 `wrongCount`）；占用（题数 / 图片张数 / 图片字节 / 日志条数）。
- 设置弹层：到点提醒开关、通知权限状态与申请、15 秒测试提醒、系统通知设置、导出 zip、从 zip 恢复、清理未引用图片、2000 上限说明。
- 备份是一个 zip：`mistake.json`（`{version, reminderOn, items}`）+ `images/<文件名>`。导出落在 `cache/exports`，再走系统分享（文件名 `寻烬-错题本-YYYYMMDD.zip`）。
- 恢复会先解到 `filesDir/mistake_images`（防 zip-slip、图片总量上限 150 MB、JSON 缺失直接报错），再整体替换题库；确认弹窗写明「当前 N 道题会被整体替换，恢复后不能撤销」，坏包抛 `FormatException` 且不清空现有题库。

### 原生提醒与深链

- 独立 `SharedPreferences`（`mistake_prefs`）存闹钟清单，渠道 `mistake_review_reminders`「错题复习」IMPORTANCE_HIGH；优先精确闹钟，系统不给精确权限时退化为非精确。
- `MistakeAlarmReceiver` 到点发通知，通知带 `route_mistake=true`；`MistakeBootReceiver` 开机 / 覆盖安装后恢复闹钟。
- 点通知（运行中或冷启动）直接落到「重做错题」页，不等首页；`MainActivity` 的 `onNewIntent` 转发 `openMistake`，Dart 侧 `listenOpen` + `takePendingOpen` 兜住冷启动。
- 设置里的「测试提醒」只排 15 秒后的一条探针（`PROBE_ID=930000001`），用来确认渠道与权限，不会污染真实复习计划。

### 横切：搜索与今日复盘

- `SearchModule` 从 8 个扩到 9 个，搜索页副标题改成「九个模块的标题与正文，一处可查」；错题按每题一条索引，正文含题干 / 答案 / 复盘 / 标签 / 错因，meta 是 `科目 · 章节 · 错因 · 状态`，详情弹层底部「打开错题本」。
- 今日复盘快照新增 `mistakeAdded / mistakeDue / mistakeReviewed / mistakeKnown`：汇总行「错题 新录 X · 待重做 Y · 今天重做 Z 次（会了 K）」仅在有数时出现；时间线写入「录入错题」「重做错题（会了 / 还错）」，判题时间排序，会了标绿。
- 脚注补一句「错题重做按判题时间记，会了 / 还错都算一次」。

### 测试与新包

- 新增 `test/mistake_test.dart` **10 项**：三天后首次到期、两次会了进掌握、还错退回三天且错误次数 +1、掌握后重新练一轮、标题缺省、到期队列顺序、科目 / 错因统计、重做日志与本周统计、备份恢复整体替换且恢复 `reminderOn=false`、坏备份抛异常不清空、反复错排序。
- 新增 `test/mistake_ui_test.dart` **5 项**：空态到录入一道、遮答案翻开会了进一周后、还错退回三天且错误次数 +1、首页第九张卡进入错题本、错题接进全局搜索与今日复盘。其中录入与复习两条断言了纯文字题不出现「图片缺失」，列表用「文字题」标记。
- 全量 `flutter test` 从 build33 的 406 项涨到 **421 项**，全过；`flutter analyze` 0 issue；日志 `C:\dev\test34_all.log` / `C:\dev\analyze34d.log`。
- 包体与哈希见下方「编译与安装」当前交付包段落。

### 端上验收记录（build34 包，emulator-5554）

- **入口与空态**：首页第九张「错题本」卡在「倒计时与纪念日」上方，副标题「拍照录入 · 三天一周 · 遮答案重做」；首次进入 0 / 0 / 0，空态引导「题库还是空的」「录入第一道」。
- **文字录入**：题干、答案、科目数学、错因「完全不会」保存后，列表出现「QuestionOne / 数学 / 不会 / 11/17 重做」，统计页总数 1。
- **图片链路**：从相册选一张 1080×2400 截图 → 裁剪页拖右下角 → 确认回录入页显示缩略图；保存后统计页显示图片 1 张、占用 63.2 KB。
- **通知**：设置里发测试提醒，通知栏出现「寻烬工具箱 · 错题复习测试」与正文「这是一条自检通知：看到它说明复习提醒能响。」，渠道是 `mistake_review_reminders`。
- **深链**：运行中 `am start ... --ez route_mistake true` 直接进重做页；`force-stop` 后冷启动同样落到重做页，不经过首页。
- **zip 恢复**：从下载目录选一个 PC 构造的 `backup.zip`（JSON 1 条 + `images/imported.png`），确认弹窗点「替换」后提示「已恢复 1 道题」，列表显示「Imported / 数学 · 函数 / 概念 / 已过期 11/13」，缩略图正常解出；再用一个 `items: []` 的空备份恢复，提示「已恢复 0 道题」，回到空态（0 / 0 / 0）。
- **排期与闹钟**：导入一条 `nextReviewAt = 2026-11-15T09:00` 的题后，列表显示「11/15 重做」；`dumpsys alarm` 里出现 `*walarm*:com.example.studyapp.MISTAKE_ALARM`，`origWhen 1794733200000` 换算为 `2026-11-15 09:00:00 +00:00`（模拟器时区 GMT），与排期一致；清空题库后该 tag 只剩历史统计快照，没有待触发项。
- **导出的前半段**：设置里点「导出 zip」后弹出系统分享面板，文件名 `寻烬-错题本-20261114.zip` 正确；模拟器分享面板只有 Quick Share / Gmail / Drive / Bluetooth，没有 Files，没法在端上直接存进 Downloads（导出文件本身已生成在应用缓存）。
- **重做闭环**（用导入制造到期题复测）：
  - 同一道「只有答案文字」的题：翻答案后直接显示 `ImportedAnswer`，不再出现空的图片占位；
  - 点「会了」→ 完成页「做了 1 道：会了 1，还错 0」→ 回列表状态变「11/21 重做」（一周后）；
  - 另导入两条到期题：纯文字题点「还错」→ toast「下次复习：11/17 09:00」，列表变「11/17 重做」，统计「反复错 Top」显示该题 2 次；
  - 第二次会了的题（stage=second）→ 列表「已掌握」，统计已掌握 1（50%），待重做 0；本周完成率 50%（做了 2 次、会了 1 次）、日志 2 条。
- **搜索与今日**：全局搜索输入 `Imported` 命中 1 条，模块标签「错题本」，meta「数学 · 函数 · 概念不清 · 11/21 重做」，详情能看题干 / 答案 / 标签 / 录入时间并「打开错题本」；「记录」Tab 汇总行「错题 新录 0 · 待重做 0 · 今天重做 2 次（会了 1）」，时间线两条「重做错题：WrongAgain 还错」「重做错题：SecondRound 会了」，会了那条标绿。
- **数据还原**：验收用的导入数据在结束前清空，错题本回到 0；账本 531 笔与 11 月 195.24 / 240.30 / 45.06、专注 / 工时 / 体重 / 训练全 0、便签 5 条、认知树 25 节点、倒计时 3 条均未改动。

### 这一版明确没做

- **不 OCR、不做题库、不自动判题**：图片只存不看内容，答案要自己写。
- **不做 SM-2 参数化算法、不做每日新题配额**：固定三天 / 一周两次，两次会了即掌握。
- **不做云同步、不做账号**：数据只在本机私有目录，换机靠 zip 备份。
- **口令加密备份留到 build35**：这一版 zip 不加密，设置里也没写密码入口。
- **相机拍照与剪贴板取图没在模拟器上验**：模拟器相机是虚拟场景，剪贴板也没构造出带 URI 的图片；两条链路都走同一套裁剪与压缩，代码已接好，但没有端上证据。
- **三天的真实到点没等**：系统时间不能改，只能用导入过期题 + 15 秒探针验证「能排上、能响、能直达」；真实三天 / 一周的到点没有等满。
- **导出不能从端上直接存 Downloads**：分享面板没有 Files，导出文件在应用缓存里；要落盘得走 Quick Share / Drive 等目标，这一版没有做「保存到指定目录」的入口。

<a id="sec-24"></a>
## 全量加密备份与迁移（build35）

build34 的错题本与 build30 的三模块备份都是「一个模块一份文件」，换机要逐个导出、逐个恢复；build35 改成**九个模块打成一份带口令的 `.xbk`，换机或重装一次恢复**。这一版只解决数据搬家，不碰云同步、不做账号、不做口令找回。

```
lib/backup/backup_crypto.dart
lib/backup/backup_modules.dart              # build38：恢复范围与 prefs 键映射
lib/backup/restore_scope_dialog.dart        # build38：恢复范围勾选
lib/backup/backup_snapshot.dart
lib/backup/backup_service.dart
lib/backup/backup_page.dart
lib/ledger/services/ledger_reminder.dart   # 固定支出提醒抽成统一出口
test/backup_test.dart                       # build35 时 4 项；build38 后 10 项
test/backup_ui_test.dart                    # build35 时 1 项；build38 后 2 项
```

### 备份范围

- 九个模块：错题本、账本、工时、专注、体重与训练、便签、认知树、倒计时、计算器；外加外观设置（`theme_mode` / `theme_seed`）。
- 白名单键：
  - 错题 `mistake_book_v1`；
  - 账本 `ledger_data_v1`、`ledger_data_v1_raw`；
  - 工时 `work_data_v1`；
  - 专注 `focus_data_v1`；
  - 体重训练 `fit_data_v1`；
  - 便签 `memo_enc_v1`、`memo_key_v1`；
  - 认知树 `trees`、`default_tree_id`；
  - 倒计时 `countdown_data_v1`；
  - 计算器 `tax_records_v1`、`tax_favorite_calcs_v1`、`tax_ledgers_v1`、`tax_disclaimer_ok_v1`；
  - 外观 `theme_mode`、`theme_seed`。
- 便签正文是 AES-CBC 密文，密钥也在本机 prefs，所以 `memo_key_v1` 必须一起进包；否则换机后便签打不开。
- 认知树正文里的图片是应用私有目录绝对路径（`filesDir/note_images`）。恢复时先把图片写回当前目录，再把 `trees` 里的 `p` 前缀改到当前目录；错题图片按文件名存 `promptImage` / `answerImage`，同样按当前 `mistake_images` 目录重写。
- `focus_run_v1`（进行中的这一轮番茄）**故意不进备份**：恢复后不把别人机器上的计时状态带过来，也不覆盖当前正在跑的番茄。旧的三模块备份与记账 JSON 备份入口保留，但与 `.xbk` 互不兼容。

### `.xbk` 文件格式

```
magic "XJBK"        4 B
version             1 B   （当前 1）
kdf                 1 B   （1 = PBKDF2-HMAC-SHA256）
iterations          4 B   大端，当前 100000
salt               16 B   Random.secure()
nonce              12 B   Random.secure()
ciphertext + tag    ...   AES-256-GCM，tag 128 bit
```

- 头部 38 B 同时作为 GCM 的附加认证数据：改版本、改迭代次数、换 salt / nonce、翻转密文任意一字节都会认证失败。
- 口令经 PBKDF2 100,000 次派生出 32 B 密钥；错口令与密文损坏统一抛「口令不对，或者备份文件被改坏了」，不区分具体原因。
- 加密后的内容是一个 zip：`manifest.json` + `notes/<文件名>` + `mistakes/<文件名>`。manifest 记录 schema `xunji-full-backup`、version 1、createdAt、prefs（带类型 `s/b/i/d/sl`）、图片清单、导出时九模块计数、缺失便签图数。
- 解包防护：文件数 ≤ 5000、解压总字节 ≤ 256 MB、manifest ≤ 8 MB；校验 schema / version；图片名禁止 `/`、`\`、`..`。
- 导出文件名 `寻烬全量备份-yyyyMMdd-HHmmss.xbk`（build36 起精确到秒），先落在应用 `cache/exports`，同时留一份到 `filesDir/backups`，再走「保存到手机下载目录」或系统分享。

### 页面与操作

- 「我的」页在「外观与主题」之后新增「数据与迁移」区块，入口「备份与迁移 / 九个模块 · 口令加密 · 换机一键恢复」。
- 备份中心：hero 卡「一份文件装下九个模块」、九个模块 chips、导出与恢复两个按钮、本机备份区（build36 起替代原来的单份「最近导出卡」）、三条规则、底部说明。
- 导出：口令要输两次，至少 8 位；不一致或过短内联报错。底部固定警告「忘记口令就永久打不开，App 不保存口令，也没有找回入口」。
- 导出结果弹层：创建时间、大小、图片数、九模块条数；build36 起多一段「已在本机备份留一份，最多保留最近 5 份；卸载 App 会清掉，长期保存仍建议存到下载目录」。主按钮「保存到手机下载目录」，次按钮「用系统分享发出」，再下面「先不保存」。保存走原生 `saveToDownloads`（`MediaStore.Downloads`，Q+ 用 `IS_PENDING`，失败删除占位记录），返回「下载/<文件名>」；分享面板没有 Files 时也能直接落盘。
- 恢复：`pickDocument(anyFile: true)` 打开系统选择器，`.xbk` 可见；输一次口令，错口令弹「打不开这份备份」+「重新输入 / 取消」，不碰现有数据；正确后预览创建时间、大小、图片数、九模块条数，底部红色「覆盖并恢复」；完成弹层「恢复完成」。build38 起预览改成十个恢复范围逐项勾选，主按钮随勾选数量变化。
- 恢复后刷新：账本 / 工时 / 专注 / 体重 / 错题 `load(force: true)`，便签 / 倒计时 / 认知树 / 计算器 `reload()`，主题与种子重新载入；随后重建错题、便签、倒计时、固定支出四类提醒。首页在回到页面时自然刷新。
- 全量备份本身已经覆盖账本，导出或恢复成功后会把账本的 `lastBackup` 记为当前时间，记账页不再显示「还没导出过备份」的矛盾提示；写入前先确保账本已加载，避免空账本被回写。

### 恢复与回滚

- `BackupService.restore` 先写图片（便签图 + 错题图），再替换白名单 prefs；备份里缺的键执行 `remove`，不是合并。build38 起 `restore` 接受 `moduleIds`，只写选中模块的键与图片，未选键不读不写。
- 恢复前抓一份白名单所有键的原值；prefs 写入失败时按原值回滚。图片已经落盘的部分可能留下孤儿文件，由便签 / 错题的未引用图片清理逻辑回收。
- 恢复是覆盖，不是合并。build36 起在真正写回前会先用当次恢复口令把当前九模块数据和图片做成一份「恢复前快照」，留在 `filesDir/backups`；快照写失败就中止覆盖。build38 起「覆盖」的单位变成勾选范围：勾选的模块整体替换，未勾选的保持本机现状；快照仍抓当前全量数据。

### 测试

- 新增 `test/backup_test.dart` **4 项**：同口令 roundtrip 与头部结构；错口令 / 翻转密文一字节抛异常；九模块计数、便签图与错题图进包、恢复后便签图路径改到新目录且旧路径不再出现、`theme_mode` 保留；错口令打不开、正确口令能预览。
- 新增 `test/backup_ui_test.dart` **1 项**：页面写全九个模块、口令过短 / 两次不一致被拦、导出与恢复入口都能打开、关闭弹层回页。UI 测试只测页面与校验，不在 `testWidgets` 的 fake async 里跑真实文件与 PBKDF2。
- 全量 `flutter test` 在 build35 时从 build34 的 421 项涨到 **426 项**，全过；`flutter analyze` 0 issue；日志 `C:\dev\test35_final.log` / `C:\dev\analyze35_final.log`。build36 在此基础上新增 3 项，总数 **429 项**，见下文 build36 章节。

### 端上验收记录（build35 包，emulator-5554）

- **导出**：2026-11-14 05:11，1.10 MB、12 张图；计数错题 0 / 账本 531 / 工时 0 / 专注 0 / 体重训练 0 / 便签 5 / 认知树 25 / 倒计时 3 / 计算器 2。
- **保存到下载**：点「保存到手机下载目录」后提示「已保存：下载/寻烬全量备份-20261114-0511.xbk」，`/sdcard/Download` 里实际 1,157,007 B；拉回 PC 的 SHA256 为 `A1EA57DD2C70774A1B894AB3C2028885C9137CC1DDE50A2D2301060FE0E27475`。
- **错口令**：输入 `Wrong12345` 后弹「打不开这份备份 / 口令不对，或者备份文件被改坏了」，可「重新输入」或「取消」；现有数据未变。
- **正确口令**：输入 `Test12345678` 后进入预览，九模块计数与导出时一致；点「覆盖并恢复」出现「恢复完成」，图片 12 张已放回当前目录。
- **模拟重装**：`pm clear com.example.studyapp` 清空全部应用数据（等价于卸载重装后的空数据），Downloads 里的 `.xbk` 仍在；重新打开 App → 备份与迁移 → 从备份恢复 → 选 Downloads 里的文件 → 输口令 → 覆盖恢复。
- **恢复后回读**：账本回到 531 笔，11 月支出 195.24 / 收入 240.30 / 结余 45.06，微信 -77.56；便签 5 条、倒计时 3 条；计算器历史 2 条（劳务报酬 15,360.00、综合税费 188,005.94）；全局搜索显示「已索引 564 条」，分项为认知树 25 / 便签 5 / 记账 531 / 倒计时 3；恢复完成弹层显示 12 张图；记账页「还没导出过备份」提示消失。
- **数据格式校验**：导出的 `.xbk` 头部为 `XJBK`、version 1、kdf 1、iterations 100000，salt 16 B、nonce 12 B、GCM tag 16 B；错口令与翻转密文都由单测覆盖。

### 这一版明确没做

- **没有口令找回**：口令只参与本机解密，App 不保存、不上传；忘记口令永久打不开。
- **build35 当时不恢复单个模块**：全量恢复整体替换九模块 + 外观；build38 已改成按恢复范围勾选，未勾选模块保持本机现状。
- **不兼容旧备份**：build30 三模块备份、记账 JSON 备份的格式与 `.xbk` 不同，备份中心不提供旧格式导入；旧入口保留在原模块设置里。
- **不做云同步**：`.xbk` 只在用户选择的位置，App 不上传。
- **图片进包但不清理孤儿**：导出时整个 `note_images` / `mistake_images` 目录都打进去，包括已删除便签留下的孤儿图；恢复后由各模块的清理逻辑处理，不在导出时扫描引用关系。
- **Android 10 以下的保存路径未实测**：`saveToDownloads` 在 Q+ 走 `MediaStore.Downloads` 已验证；低于 Q 的直写 `Environment.DIRECTORY_DOWNLOADS` 分支代码已写，但模拟器是 API 37，没有旧系统证据。

<a id="sec-25"></a>
## 备份保留与恢复前快照（build36）

build35 解决了「一份文件搬家」，但导出只落在 `cache/exports`，系统清缓存就可能没了；恢复又是直接覆盖，误点没有回头路。build36 在不动 `.xbk` 格式的前提下补两件事：**本机自动留档，按份数保留；覆盖前自动用当次恢复口令留一份当前数据的快照。**

```
lib/backup/backup_store.dart                  # 新增：落盘、5 / 3 保留、列表、删除、文件名解析
lib/backup/backup_service.dart                # export 双写；snapshotBeforeRestore；秒级文件名
lib/backup/backup_page.dart                   # 本机备份区、管理弹层、删除确认、_restoreFromPath、快照文案
lib/services/transfer_service.dart            # backupsDir()
android/.../MainActivity.kt                   # transfer 通道 backupsDir + filesDir/backups
test/backup_store_test.dart                   # 2 项：7 份手动留 5、5 份自动留 3、同秒不覆盖、定向删除
test/backup_ui_test.dart                      # 页面增加本机备份区滚动断言
```

### 留档目录与保留策略

- 目录：`filesDir/backups`，应用私有。系统清缓存不会删；卸载 App 会一起清掉，所以长期保存仍要另存 Downloads。
- 手动导出留最近 **5 份**；恢复前快照留最近 **3 份**；两类分开计数，快照不会挤掉用户主动导出的备份。
- 手动文件名 `寻烬全量备份-yyyyMMdd-HHmmss.xbk`，自动文件名 `恢复前快照-yyyyMMdd-HHmmss.xbk`；同一秒重复保存自动加 `-2` 后缀，不再互相覆盖。
- `BackupStore.list` 只收自己命名且非空的 `.xbk`，按创建时间从新到旧；同一秒的 `-2`、`-3` 后缀按后写优先排序，清理时不会把最新一份当成最旧删掉。`delete` 只允许删自己命名的文件，删前校验前缀。
- 恢复本机快照时，先写新快照但不立即清理（`pruneNow: false`）：如果先清理，正在恢复的那份源文件可能被删掉。恢复完成、源文件已读进内存后，页面刷新列表时再按 3 份清理。
- `prune` / `list` 对个别文件删不掉的异常做兜底：清理失败不会让整个列表消失，也不会把一次已经写成功的导出判成失败。
- 留档失败不阻断本次导出：`BackupExportResult.stored` 为 null 时，结果弹层明说「本机留档没有成功，这次只有缓存文件」。

### 恢复前自动快照

- 触发点：用户确认「覆盖并恢复」之后、真正写回之前。顺序是 `captureDraft → toZipBytes → BackupCrypto.encrypt → BackupStore.save(auto: true)`，再做 `restore`。
- 快照加密口令就是当次恢复输入的口令，不额外设口令；恢复完成弹层和备份页都写明「口令与本次恢复相同」。
- 快照写失败则中止覆盖，不进入恢复；恢复中途失败仍沿用 build35 的 prefs 原值回滚。
- 从 Downloads 选文件和从「本机备份」点「用这份恢复」共用同一条 `_restoreFromPath` 链路，两条入口都会先做快照。

### 页面变化

- 「本机备份」区：空态提示；有数据时显示「共 N 份 · 总大小」和每行「类型 / 时间 / 体积」；手动备份带「手动备份」，自动快照带「自动」角标。
- 点一行打开管理弹层：`用这份恢复`、`保存到手机下载目录`、`用系统分享发出`、`删除这份`、`关闭`。
- 删除有二次确认，文案说明「已存 Downloads 的那份不受影响」；删除只影响本机留档。
- 规则卡第二条、恢复预览警告、恢复完成弹层都改成 build36 口径：覆盖前先留快照，留档失败就不覆盖。

### 测试与端上验收

- `flutter test` 从 build35 的 426 项涨到 **429 项**，全过；`flutter analyze lib test` 0 issue；日志 `C:\dev\test36_final.log` / `C:\dev\analyze36_final.log`。
- 新增 `test/backup_store_test.dart` 3 项：手动 7 份只留 5、自动 5 份只留 3 且总数 8；同一秒重复保存不覆盖且 `-2` 可解析、删除只删指定一份；同一秒连续 4 份快照时后写的 `-2/-3/-4` 按新到旧排序，先写不清理会保留 4 份、清理后留最新 3 份。
- 端上导出：2026-11-14 06:19，1.10 MB、12 张图，计数错题 0 / 账本 531 / 工时 0 / 专注 0 / 体重训练 0 / 便签 5 / 认知树 25 / 倒计时 3 / 计算器 2；结果弹层显示本机留档说明，关闭后「本机备份」出现 1 份手动备份。
- 端上恢复：选 Downloads 里的 `寻烬全量备份-20261114-0511.xbk`，输 `Test12345678` 解锁并预览；点「覆盖并恢复」后完成弹层显示「恢复前快照已保存：2026-11-14 06:23 · 1.10 MB。口令与本次恢复相同」；本机列表变成 2 份，新增一条「恢复前快照 / 自动」。
- 端上管理：从 06:23 快照点「用这份恢复」，再次走完口令、预览、覆盖，完成后生成 06:26 的第二份快照，列表 3 份；force-stop 后重开，列表仍是 3 份，留档持久化正常。
- 端上删除：打开 06:23 那条的管理弹层，点「删除这份」，二次确认写明「删除后无法从本机备份找回；如果已经保存到手机下载目录，那一份不受影响」；确认后列表从 3 份变 2 份，06:19 的手动备份仍在。
- 端上保存：在快照管理里点「保存到手机下载目录」，`/sdcard/Download/恢复前快照-20261114-062621.xbk` 实际 1,157,039 B。
- 修复后复验：重新构建（`75,404,079 B` / SHA256 `CCFC8BD6...13AF0`）并 `adb install -r` 覆盖安装，冷启动进入「备份与迁移」，本机 2 份（手动 06:19 + 快照 06:26）仍在，总数 2.21 MB，说明留档在覆盖安装后保留、列表读取正常。
- 满 3 份复验：从 06:26 快照连续恢复两次，生成 06:44、06:45 快照，列表变成 3 份自动快照；再从最旧的 06:26 恢复，完成弹层显示新快照 06:46 已保存，列表最终为手动 06:19 + 快照 06:44 / 06:45 / 06:46 共 4 份 4.41 MB，06:26 已被清理。这一轮同时走到了「先写不清理、恢复完成后再 prune」的真实路径。
- 构建：release APK `75,404,079 B`（2026/11/14 14:36:36），SHA256 `CCFC8BD6506CAEA6F1025492D6E4CB082A739B81CEA8CE5B3AA3F00AD2913AF0`；比 build35 的 75,174,739 B 增加 229,340 B。

### 这一版明确没做

- 只有按份数保留，没有总容量上限，也没有「全部清空」按钮；单份大小仍由九模块数据和图片决定。
- 自动快照只留在本机 `filesDir/backups`，不自动同步到 Downloads；要长期保存仍需手动另存。
- 删除本机备份不可撤销；卸载 App 会清掉全部本机留档，Downloads 里已另存的那份不受影响。
- 快照复用当次恢复口令，不提供单独的快照口令；忘记当次口令，快照也打不开。

<a id="sec-26"></a>
## 备份管理收口（build37）

build36 的本机留档只能按份数轮换，用户没法保住某一份，也没法一次清空。build37 在不改 `.xbk` 格式、不改恢复链路的前提下，把本机备份的管理面补齐：**单份锁定、总容量上限、全部清空、保留份数可调。**

```
lib/backup/backup_store.dart                  # 重写：隐藏元数据、保留策略、锁定、容量清理、clearAll
lib/backup/backup_page.dart                   # 重建：保留设置、锁定/解锁、清空全部、超限提示
test/backup_store_test.dart                   # 6 项：build37 新增 3 项
test/backup_ui_test.dart                      # 原有页面测试仍通过
```

### 元数据与保留策略

- 策略和锁定状态写在 `filesDir/backups/.xuni_backup_meta.json`，与 `.xbk` 同目录但是隐藏文件；`BackupStore.list` 不会把它当备份列出来。
- 默认手动 **5 份**、恢复前快照 **3 份**、总容量 **100 MB**。两类份数分开计数，快照不挤手动备份。
- `manualKeep` 允许 2–10，`autoKeep` 允许 1–6，容量允许 1 MB–2 GB；UI 只暴露手动 3/5/8/10、自动 2/3/5、容量 50/100/200/500 MB。数据层下限放低是为了单测能构造小文件覆盖容量逻辑，不代表界面档位。
- `writePolicy` 保存后立即按新规则清理一次；`readPolicy` 读不到或字段损坏时回默认值，不让坏元数据卡住整个列表。
- 清理顺序：先按份数轮换，再按总容量从最旧开始删；容量清理**至少留 1 份**，避免把目录删空。
- 锁定项不参与份数轮换，也不参与容量清理；解锁后重新参与。锁定只挡自动清理，不挡手动删除。
- `clearAll` 删除目录里全部 `.xbk`，**包括已锁定的**，返回实际删除份数；元数据保留，策略不重置。
- `delete` 删除单份时同步把它从锁定集合里移除，避免留下指向已删文件的脏锁定。
- `save(pruneNow)` 保留 build36 的语义：恢复前快照仍传 `false`，先写不清理，等恢复完成、源文件已读进内存后再统一 prune，防止把正在恢复的源文件删掉。

### 页面变化

- 本机备份卡顶部改成「共 N 份 · 总大小 / 上限 X MB」；超过上限时整行变红并显示「已超过上限」，卡片里再补一行「锁定项不参与清理，全部锁定时可能超过上限」。
- 每行仍是「类型角标 + 时间 + 体积」，锁定项多一个「已锁定」角标；点行打开管理弹层。
- 管理弹层动作：`从这份恢复`、`保存到下载目录`、`分享`、`锁定这份 / 解锁这份`、`删除这份`、`关闭`。锁定/解锁和删除同一行左右分列。
- 页脚新增「保留设置」与「清空全部」。保留设置弹层三组选项（手动份数 / 快照份数 / 总容量），每行四个/三个等宽 chip；选完点「保存设置」，保存后 toast「保留设置已保存，并按新规则清理了一次」。
- 「清空全部」二次确认写明「将删除本机留档里的 N 份备份，共 X MB，包括已锁定的；下载目录里另存的文件不受影响；这个操作不能撤销」。
- 单个删除确认写明「只删本机留档；下载目录里另存的文件不受影响」。
- `500 MB` 选项原来在 `Wrap` 里被挤到第二行，build37 收尾时改成等宽 `Row`，四个容量档位同排。只改 `Row` 还不够：`ChoiceChip` 自带的左右内边距加上选中勾选图标，把「100 MB」的「B」挤出可视区，标签被截成「100 M」；先后收窄 `padding`、收紧 `labelPadding` 都没解决，最终关掉勾选图标，用选中底色加粗字重表示选中，`padding: 0`、`labelPadding: 4`、字号 13，装机复验四个档位完整同排。

### 事故与页面重建

- 为替换本机备份卡片段落，误用了整文件 `Write`，把原约 1240 行的 `backup_page.dart` 覆盖成 180 行，工程一度不可编译。
- 工程不是 git 仓库（`git status` 返回 fatal: not a git repository）；VS Code 本地历史没有该文件记录；`Code\Backups` 为空；OneDrive 与 `C:\dev` 下都没有 `.bak`；`app.dill` 只有字符串与符号，不能还原源码。
- 因此当前页面是按 build36 README、现有测试、`backup_service` / `backup_store` 接口重建的约 1400 行实现，不是事故前原文件。备份范围、导出双写、恢复选择与口令、预览、覆盖、恢复前快照、九个 store 重新读盘、本机列表与管理、保存下载、分享、删除确认、忙碌遮罩都保留；视觉细节与部分交互文案可能与 build36 原实现不同，以现有页面实测为准。
- 重建时把口令输入从 `TextEditingController` 改成无 controller 的 `TextField + onChanged` 局部变量，避免 bottom sheet 退场动画里 controller 被提前 dispose；管理动作 `switch` 补了 `break`。

### 测试与端上验收

- `flutter analyze`：0 issue，日志 `C:\dev\analyze37_final.log`。
- `flutter test`：**432 项全部通过**，日志 `C:\dev\test37_full5.log`。build36 是 429 项，build37 新增 3 项 store 测试。
- `test/backup_store_test.dart` 6 项：原 build36 的 3 项（手动 7 份留 5、自动 5 份留 3、同秒 `-2` 不覆盖、定向删除、先写不清理后 prune）+ build37 的 3 项（保留设置写入后按新份数清理、`clearAll` 返回实际删除数；锁定项跳过份数轮换与容量清理、解锁后恢复参与、`clearAll` 连锁定一起删；总容量上限至少留 1 份）。
- `test/backup_ui_test.dart` 在原有用例里补了一段保留设置检查：滚动到空态卡片、打开保留设置，确认「手动备份保留份数 / 恢复前快照保留份数 / 本机备份总容量上限」三组标题都在，3/5/8/10 份、2/3/5 份、50/100/200/500 MB 九个档位都能找到，再关掉弹层继续原来的导出与恢复校验。这只证明文案与控件存在，视觉截断仍需端上截图确认。
- 端上装机后：首页九卡不变；备份页顶部「一份文件装下九个模块」、九模块范围、导出/恢复按钮正常；本机 4 份 4.41 MB / 上限 100 MB，列表为 06:46、06:45、06:44 快照与 06:19 手动备份；页脚「保留设置 / 清空全部」与三条规则完整。
- 保留设置：弹层显示手动 5 / 自动 3 / 100 MB；把自动改成 2 份保存后，toast「保留设置已保存，并按新规则清理了一次」，列表从 4 份变 3 份 3.31 MB，最旧的 06:44 被清理。
- 锁定：打开 06:46 快照的管理弹层点「锁定这份」，行内出现「已锁定」，toast「已锁定；这份不会被自动清理」。随后从该快照恢复，生成 07:27 新快照；在自动只留 2 份的规则下，锁定的 06:46 仍在、未锁定的 06:45 被清理，证明锁定项确实跳过轮换。
- 解锁：再点「解锁这份」，角标消失，toast「已解锁；这份会重新参与自动清理」。
- 保存：打开手动 06:19 备份的管理弹层点「保存到下载目录」，toast「已保存到 下载/寻烬全量备份-20261114-061908.xbk」。
- 清空：点「清空全部」，确认弹窗写「将删除本机留档里的 3 份备份，共 3.31 MB，包括已锁定的」；确认后 toast「已清空 3 份本机备份」，页面回到空态，下载目录里已另存的两份 `.xbk` 仍在。
- 删除单份：确认弹窗文案与「下载目录里另存的文件不受影响」一致，取消后列表不变。
- 分享：在当前模拟器点「分享」返回「系统没有返回可用的分享目标」。这是模拟器没有能接收 `application/octet-stream` 的目标应用，代码走的是 `Intent.createChooser`；真机上是否有目标取决于已安装应用。页面已提供「保存到下载目录」作为兜底，未把分享失败误报成文件损坏。
- 最终包复验：`75,469,983 B` / SHA256 `1D771A65CE64B9D2254AACD2AA5191428CBDC98D9DD469458AEC37D2ECFFF330`，`adb install -r` 覆盖安装后冷启动；再次进「我的 → 备份与迁移 → 保留设置」，`50 MB / 100 MB / 200 MB / 500 MB` 四个档位在同一行且文字完整，选中态用底色加粗表示，不再用勾选图标；自动快照保留恢复为默认 3 份。设备本机备份当前为 0 份（前一轮「清空全部」后未再新建），页面为空态。
- 桌面副本 `C:\Users\zjf08\Desktop\项目\寻烬工具箱-Flutter版.apk` 已用最终包覆盖，字节数与哈希和构建产物一致。

### 换肤滚动闪跳修复（build37.1）

- 现象：首页九卡滑到底后点右上角主题按钮，新配色先露出列表顶部，约一瞬后跳回原来的底部位置。
- 根因：换肤采用两套完整场景叠放（旧配色 base、新配色 target），两套 `HomePage` 各有一条 `SingleChildScrollView`。用户滚到底的是可见 base；target 一直在 `Offstage` 里，滚动位置是 0。扩散时 target 从顶部露出，主题提交后 target 撤掉、base 仍在底部，于是形成「顶部一帧 → 跳到底」。不是状态栏或布局变化。
- 修复：`HomePage` 改为 `StatefulWidget`，新增可选 `ValueNotifier<double> homeOffset`；`_HomePageState` 用 `ScrollController(initialScrollOffset: homeOffset.value)` 建滚动条，监听自身滚动写回 notifier、监听 notifier 对另一条滚动条 `jumpTo`，并用 `_applyingExternal` 防重入；`MainPage` 持有一个 `_homeOffset`，两套场景的 `HomePage` 共用。新挂载的 target 在扩散第一帧就按当前底部偏移初始化，不再从 0 起跳。
- 测试：`test/widget_test.dart` 新增「首页滚到底再换肤，扩散层不会从顶部起跳」，用 1080×2400 / dpr 2.625 把基础层滚到底，断言扩散 300ms 时两层偏移一致、900ms 提交后仍大于 0。全量 **433 项通过**，`flutter analyze` 0 issue。
- 端上复验：浅色→深色、深色→浅色两个方向，扩散过程中列表都停在「工时与工资 / 学习专注 / 体重与训练 / 错题本 / 倒计时与纪念日 / 极简便签」，没有顶部帧；主题提交后仍在底部，之后滚回顶部也正常。截图 `fix_home_bottom.png`、`fix_mid1.png`、`fix_mid2.png`、`fix_back1.png`、`fix_back2.png`、`fix_back6.png`、`fix_home_top_after.png`。
- 新包 `75,469,983 B` / SHA256 `139384E95BFE9CFFC291041B970335CCE21AC002677E13D95376C5E19AAA3518`。旧包和新包的 `lib/arm64-v8a/libapp.so` 哈希不同，确认修复已编进安装包。

### 选择性恢复（build38）

build35–build37.1 的恢复只有全量语义：`applyPrefs` 遍历 17 个白名单键整体替换，预览是一个 bool 对话框，主按钮固定「覆盖并恢复」。build38 把恢复入口从「要不要覆盖」改成「覆盖哪些范围」，模块之间不合并、不做字段级 diff，只在模块级选择写回。

代码结构：

```
lib/backup/backup_modules.dart              # 新增：十个恢复范围与 17 个 prefs 键的映射
lib/backup/restore_scope_dialog.dart        # 新增：恢复范围勾选对话框
lib/backup/backup_service.dart              # restore / applyPrefs / BackupRestoreResult 增加 moduleIds / keys / modules
lib/backup/backup_page.dart                 # 预览、完成弹层、规则卡与操作区文案
test/backup_test.dart                       # 4 → 10 项
test/backup_ui_test.dart                    # 1 → 2 项
```

#### 十个恢复范围

`kBackupModules` 的顺序与页面一致：

| id | 名称 | prefs 键 | 图片目录 |
| --- | --- | --- | --- |
| mistake | 错题本 | `mistake_book_v1` | `mistakeImages` |
| ledger | 账本 | `ledger_data_v1`、`ledger_data_v1_raw` | — |
| work | 工时 | `work_data_v1` | — |
| focus | 专注 | `focus_data_v1` | — |
| fit | 体重训练 | `fit_data_v1` | — |
| memo | 便签 | `memo_enc_v1`、`memo_key_v1` | — |
| tree | 认知树 | `trees`、`default_tree_id` | `noteImages` |
| countdown | 倒计时 | `countdown_data_v1` | — |
| tax | 计算器 | `tax_records_v1`、`tax_favorite_calcs_v1`、`tax_ledgers_v1`、`tax_disclaimer_ok_v1` | — |
| appearance | 外观设置 | `theme_mode`、`theme_seed` | — |

九个数据模块沿用 build35 的 `countKey`（错题本 / 账本 / 工时 / 专注 / 体重训练 / 便签 / 认知树 / 倒计时 / 计算器）；外观设置没有条数，行内提示写「主题模式与种子色」。`kAllBackupModuleIds`、`backupModuleById`、`backupPrefKeysFor` 都由同一张表导出，测试钉住十个范围刚好覆盖全部 17 个 `kBackupPrefKeys` 且没有键被重复归属。

#### 恢复语义

- `BackupService.restore(snapshot, {Set<String>? moduleIds})`：`moduleIds == null` 保持 build35 的全量恢复；传集合只写集合内模块的 prefs 与图片。空集抛 `BackupException('至少勾选一个要恢复的模块')`；未知 id 直接报错，不做静默忽略。
- 只有勾选「认知树」才要求并复制 `noteImages`；只有勾选「错题本」才要求并复制 `mistakeImages`。只恢复账本、工时这类纯数据模块时，不会因为备份里没带图片目录而被卡住。
- `applyPrefs(..., {Set<String>? keys})`：null 仍遍历 17 键；选择性恢复只遍历选中模块的键。备份缺某个选中键时执行 `prefs.remove(key)`，即「本机这一块被清空」；未选键完全不读不写。
- 冲突处理就是模块级整体替换：同一个键不会被两个模块共用（测试保证），因此不需要合并规则；同一模块内部的记录（例如账本账户、分类、规则、视图偏好）仍按备份整体替换。
- 失败回滚只针对选中键：恢复前抓一份选中键的旧值，写回异常时逐键还原；未选键从未被改动，也不在回滚集合里。
- `BackupRestoreResult.modules` 记录实际恢复的范围；`counts` 只保留选中模块的条数，`imageCount` 只算选中范围实际复制的图片。全量恢复的 `counts` 仍是九个数据模块、`modules` 是十项。
- 恢复前自动快照仍抓当前全量数据（九模块 + 图片），用当次恢复口令加密；快照失败就中止，不进入写回。

#### 恢复预览

`showRestoreScopeDialog` 返回 `Set<String>?`，取消返回 null。对话框标题「恢复预览」，范围标题「选择恢复范围」，右上角一个文字按钮在「全不选 / 全选」之间切换；十个 `CheckboxListTile` 默认全选，每行右侧显示「备份里 N 项」，外观行显示「主题模式与种子色」。

列表上方有一行常驻说明：「未勾选的保持本机现状；勾选的整体替换成备份里的那一份。」滚动到底之前也能看到关键规则。列表下方是分条警告：只写勾选模块、未勾选保持现状、勾选模块整体替换、备份缺块会清空本机该块、确认后先自动留快照。

主按钮随勾选数量变化：

- 全选：「覆盖并恢复」；
- 部分选中：「恢复选中 N 块」；
- 空选：按钮禁用并显示「恢复选中 0 块」。

`_restoreFromPath` 先取集合，空集直接返回；`snapshotBeforeRestore` 抓全量；`restore(..., moduleIds: selected)` 只写选中范围；`_reloadStores` 仍重载全部 store。完成弹层写「已按勾选恢复 X 项内容、Y 张图片；未勾选的模块保持原样。」，计数只来自选中模块。

备份页规则卡第二条标题从「恢复是覆盖，不是合并」改成「只替换勾选的模块」；操作区按钮下方说明改成「恢复按勾选覆盖，不是合并；未勾选的模块保持本机现状，覆盖前会自动留一份当前数据的快照。」

#### 测试

- `test/backup_test.dart` 共 10 项（原 4 + 新增 6）：只恢复账本时错题 / 工时 / 主题保持本机且不复制图片；恢复认知树 + 错题本只复制各自图片并改写 `trees` 路径、便签与主题不动；选中模块在备份里缺键时清空本机该键；写回失败只回滚选中键；空集拒绝；模块映射覆盖全部备份键且无重复。
- `test/backup_ui_test.dart` 共 2 项：原页面口令 / 入口测试；新增「恢复预览：十个范围默认全选，能全不选，空选不能提交」——点「全不选」后主按钮禁用，再全选后取消账本显示「恢复选中 9 块」，确认返回的集合不含 ledger。
- 全量 `flutter test` **440 项通过**（build37.1 基线 433 + 本轮 7），`flutter analyze lib test` No issues found。日志 `C:\dev\test38_full.log`、`C:\dev\analyze38_full.log`、`C:\dev\backup_scope_tests.log`。
- UI 测试踩坑：最初在 `testWidgets` 里用真实临时文件跑 `buildBackupDraft` / `BackupService.open`，fake async 等不到真实的 `Directory.list` 与文件读取，10 分钟超时。改为手工构造 `BackupSnapshot` 并直接测 `RestoreScopeDialog`。后续不要在 `testWidgets` 里做真实文件异步读写，需要时用 `tester.runAsync`。

#### 端上验收

设备 Medium_Phone_API_37.0（1080×2400），口令 `test1234`：

1. 「我的 → 备份与迁移 → 导出加密备份」生成 `寻烬全量备份-20261114-091036.xbk`，1.10 MB、12 张图片；计数错题 0 / 账本 531 / 工时 0 / 专注 0 / 体重训练 0 / 便签 5 / 认知树 25 / 倒计时 3 / 计算器 2。
2. 恢复预览显示十行；「外观设置 / 主题模式与种子色」在对话框内上滑后可见。「全不选」后主按钮变灰「恢复选中 0 块」，右上角变「全选」；只勾「账本」后按钮「恢复选中 1 块」。
3. 验收设计：先往账本新增一笔 0.99 元支出（总额 195.24 → 196.23，新增 11 月 14 日「餐饮 -¥0.99」），再把主题从浅色切成深色；然后只勾「账本」恢复。
4. 完成弹层「已按勾选恢复 1 项内容、0 张图片；未勾选的模块保持原样。」+「账本 531」+「恢复前快照已保存：恢复前快照-20261114-092229.xbk」。
5. 恢复后回读：账本回到 195.24，0.99 那笔消失；主题仍是深色，未选的外观设置未被覆盖。选中写回与未选保持现状双向都成立。
6. 恢复前快照生成后本机备份从 1 份变 2 份、2.21 MB；列表同时出现「恢复前快照 / 自动」与「手动备份」。

截图在 `C:\Users\zjf08\AppData\Local\Temp\flutter_shots\`：`b38_scope_dialog.png`、`b38_scope_scrolled.png`、`b38_scope_empty.png`、`b38_only_ledger.png`、`b38_restore_done.png`、`b38_after_restore_ledger.png`、`b38_dark.png`、`b38_ledger_added2.png`；最终包复验另有 `b38final_backup.png`（操作区新文案）与 `b38final_scope.png`（恢复预览滚动到外观设置与底部警告）。

端上踩坑两条：

- 第一次输恢复口令报「口令不对，或者备份文件被改坏了」。原因是此前用 `adb shell input text` 连续输入两次时只聚焦了第一个输入框，第一次导出密码实际变成 16 位。清空重输、每次用 `uiautomator dump` 核对密码框为 8 个圆点后恢复成功。这是 adb 输入焦点问题，不是 App 校验缺陷。
- 估算截图坐标多次点空。Read 展示的截图约 900×2000，设备实际 1080×2400，坐标一律以 `uiautomator dump` 的 `bounds` 中心点为准。

- 最终包：`75,437,215 B` / SHA256 `B752CD529233965E987826C0CA0B0CCE0C54A545523F3DCFCEE65F61FC579EB7`，构建时间 2026-11-14 17:29:07，构建日志 `C:\dev\build38_final.log`。`adb install -r` 覆盖安装后逐项核对：操作区说明「恢复按勾选覆盖，不是合并；未勾选的模块保持本机现状，覆盖前会自动留一份当前数据的快照。」、规则卡标题「只替换勾选的模块」、预览顶部常驻说明「未勾选的保持本机现状；勾选的整体替换成备份里的那一份。」均在端上可见；滚动后第十行「外观设置 / 主题模式与种子色」与底部完整警告也在。该包已包含文案修复前的所有逻辑，仅补了这三处文字，未再改动恢复行为。
- 桌面副本 `C:\Users\zjf08\Desktop\项目\寻烬工具箱-Flutter版.apk` 已用最终包覆盖，字节数与哈希和构建产物一致。

### 这一版明确没做

- 不做云同步、账号、口令找回；锁定只在本机有效，卸载 App 会连同留档与元数据一起清掉。
- build37.1 及以前不做选择性恢复（只恢复某个模块），恢复是九个模块整体覆盖；build38 已支持按模块勾选，仍是模块级整体替换，不做记录级合并。
- 不做 CSV / JSON 数据导出入口；build38 完成后这两项是下一顺位（build39 已补：见下一节）。
- 容量上限只按留档文件总字节算，不含 `cache/exports` 与 Downloads 里的副本；UI 只给四档，不支持输入任意值。
- 全部锁定导致份数或容量超限时只提示、不自动清理；要腾空间必须手动解锁或删除。

<a id="sec-27"></a>
## 数据导出与搜索直达（build39）

build39 按用户确认的顺序做两件事：先补记账 / 错题本 / 便签 / 倒计时四类数据的 CSV 与 JSON 导出，再把全局搜索结果从「只到模块首页」改成落到对应条目。

### 导出层

记账、便签、倒计时原本各有 `LedgerExport` / `MemoExport` / `CountdownExport`，本轮没有重写，只把重复的落盘与分享收进 `lib/export/export_writer.dart`：

- `ExportWriter.csv` 统一在每个 CSV 前加 UTF-8 BOM，单元格规则为 `"${v.replaceAll('"', '""')}"`；
- `ExportWriter.stamp` 生成 `YYYYMMDD-HHmm`，文件名沿用 `寻烬-模块-时间.csv/json`；
- `ExportWriter.shareText` 写入 `cacheDir/exports` 后走既有 `shareFile` 通道，失败返回 null，不抛到页面。

错题本原先只有 zip 备份，没有表格导出；新增 `lib/mistake/data/mistake_export.dart`：

| 格式 | 内容 | 文件名 |
| --- | --- | --- |
| CSV | 固定 17 列：标题 / 科目 / 章节 / 标签 / 错因 / 阶段 / 还错次数 / 录入时间 / 最后修改 / 下次复习 / 最近重做 / 题干 / 答案 / 复盘 / 题干图 / 答案图 / 编号 | `寻烬-错题本-YYYYMMDD-HHmm.csv` |
| JSON | `format: xunjin-mistake-export`、`v: 1`、`exportedAt`、`count`、`items`、`reviewLog` | `寻烬-错题本备份-YYYYMMDD-HHmm.json` |

错题 CSV 保留题干与答案里的换行，图片列只写文件名，不写绝对路径；错题 JSON 不复用 `backupJson()`，避免把恢复专用的 `savedAt` 带进导出结构。

### 统一入口

`lib/export/data_export_service.dart` 定义 `DataExportKind { ledger, memo, countdown, mistake }` 与 `DataExportFormat { csv, json }`，负责加载四个 store、给页面数量摘要，并把导出动作转发到四个模块的 exporter。

`lib/export/data_export_page.dart` 是「我的 → 数据与迁移 → 导出数据」进入的页面，四张模块卡各带数量摘要、说明和 CSV / JSON 两个按钮；底部规则卡写明三件事：文件是明文、CSV 带 BOM、要加密或换机整体恢复走「备份与迁移」。专注、工时、体重训练这一轮不纳入，因为没有稳定的明细字段口径；直接导出会把内部字段固化成对外格式，后面改模型就会破坏兼容。

### 搜索直达

`SearchDoc` 新增 `entryId`、`parentId`、`entryKind`。`SearchService` 的八个 `_collect*` 全部把条目 id 带出，搜索结果不再只记模块：

| 模块 | 点「打开这一条」落到 |
| --- | --- |
| 认知树 | 文件夹 → `FolderDetailPage`；笔记 → `FileDetailPage(treeId, nodeId)` |
| 便签 | `MemoDetailPage(id)` |
| 记账 | `LedgerPage(initialEntryId)`；开启锁屏时 `LedgerLockPage(initialEntryId)`，解锁后继续定位 |
| 专注 | `FocusPage(initialSessionId)`，加载后展开科目、日期、时长、备注 |
| 工时 | `WorkPage(initialShiftId)`，把月份切到该班次并打开编辑面板 |
| 体重 / 训练 | `FitPage(initialRecordId, initialWeight)`，按类型切 tab 并展开详情 |
| 倒计时 | `CountdownDetailPage(eventId)` |
| 错题 | `MistakeBookRouter.openDetail`，有题进 `MistakeEditPage`，无题回退错题首页 |
| 计算器 | 仍进 `CalcHubPage`，计算器没有持久化条目 |

详情弹层按钮文案从「打开记账」这类模块名，改成 `doc.entryId.isEmpty ? '打开模块' : '打开这一条'`；没有 id 的旧路径仍回退模块首页。

### 测试与端上验收

- 新增 `test/mistake_export_test.dart` 2 项：错题 CSV 带 BOM、固定列序、引号转义、图片只写文件名；错题 JSON 保留全部字段与重做日志。
- 新增 `test/data_export_page_test.dart` 1 项：导出页显示四类模块、CSV / JSON 按钮 key 与明文说明；测试视口 600px 放不下第四张卡，先查前三张，`drag(ListView, Offset(0,-700))` 后查错题本与规则卡。
- `test/search_test.dart` 新增「每条索引都带条目 id」1 项，并把页面测试改成点「打开这一条」后断言出现 `2026-11-14 12:30`，验证直达账本详情弹层。
- 全量 `flutter test` **444 项通过**，`flutter analyze lib test` No issues found。日志 `C:\dev\test39_final.log`、`C:\dev\analyze39_final.log`。
- 端上（模拟器 1080×2400）从「我的 → 导出数据」逐个点了 8 个按钮，系统分享面板显示的文件名分别为 `寻烬-记账-20261114-1009.csv`、`寻烬-记账备份-20261114-1009.json`、`寻烬-便签-20261114-1011.csv`、`寻烬-便签备份-20261114-1011.json`、`寻烬-倒计时-20261114-1010.csv`、`寻烬-倒计时备份-20261114-1010.json`、`寻烬-错题本-20261114-1011.csv`、`寻烬-错题本备份-20261114-1011.json`。
- 搜索直达端上验了三条：关键词 `2026` 命中账本后点「打开这一条」落到该笔详情（时间 2026-10-14 10:50、账户微信、备注拼多多单号）；同一关键词命中倒计时 Payday 后落到 `CountdownDetailPage`；关键词 `alarm` 命中便签 `alarmn55` 后落到 `MemoDetailPage`。当前模拟器里专注 / 工时 / 体重训练 / 错题为 0 条，这四类的点击路径由条目 id 测试与编译保证，未做无数据页面的端上点击。
- 端上文件落在 App 私有 `cache/exports`，release 包不可 `run-as`，因此只核对了分享面板文件名与入口；BOM、列序、引号转义由单元测试钉住，未在 Excel / WPS 里二次打开。分享面板是系统 UI，导出动作本身没有新增原生通道。

build39 最终包：`75,617,511 B` / SHA256 `426B7B02A4B1DF8CEA409770FAADE2F1AAE3D0168BFD32F9179937A00ABA8B0F`，构建日志 `C:\dev\build39_final.log`。

<a id="sec-28"></a>
## 备份格式 v2 与旧备份迁移（build40）

build40 把备份 manifest 从 v1 升到 v2，并补了一套接近上限数据量的往返测试。加密容器没有动：`BackupCrypto.version` 仍是 `1`，头结构仍是 `XJBK + version 1 B + kdf 1 B + iterations 4 B + salt 16 B + nonce 12 B`，头部继续作为 AES-256-GCM 的 AAD。容器版本决定怎么解密，manifest 版本决定解密后的 JSON 怎么读，两者分开演进。

### 为什么升 v2

v1 的 `manifest.counts` 用中文显示名做键：`账本`、`错题本`、`认知树`……恢复时直接按这些字符串取数。模块一旦改名、换文案或以后做多语言，旧备份的计数就会错位，甚至把「工时」的数算到「专注」上。

v2 改成按模块 id 计数：

```json
"moduleCounts": {
  "mistake": 1,
  "ledger": 2,
  "work": 0,
  "focus": 0,
  "fit": 0,
  "memo": 0,
  "tree": 1,
  "countdown": 0,
  "tax": 0
}
```

九个 id 与 `kBackupModules` 一一对应，显示名只影响界面，不再参与持久化。

### 常量与迁移器

- `lib/backup/backup_format.dart` 只放 manifest 常量：`kBackupSchema = 'xunji-full-backup'`、`kBackupVersion = 2`、`kBackupMinVersion = 1`。
- `lib/backup/backup_version.dart` 的 `BackupManifestMigrator.normalize` 负责版本判定和迁移，返回 `NormalizedBackupManifest`（`data`、`sourceVersion`、`formatVersion`、`moduleCounts`）。
- `lib/backup/backup_exception.dart` 承载 `BackupException`，`backup_snapshot.dart` 继续 `export` 它，原来 `import backup_snapshot.dart` 的地方不用改 import。
- `BackupModule.count` 改为接收 `Map<String, int>`，断开 `backup_modules.dart` 对 `backup_snapshot.dart` 的依赖，避免迁移器一进来就形成循环 import。

迁移规则：

| 输入 | 处理 |
| --- | --- |
| v1，带 `counts` | 按 `kBackupModules` 的 `countKey` 映射成模块 id；未知中文标签忽略 |
| v1，无 `counts` | `moduleCounts` 保持空，由 `BackupSnapshot` 从恢复后的 prefs 重算 |
| v2，带 `moduleCounts` | 只接受九个已知模块 id，负数与未知键忽略 |
| 版本 0 / 缺版本号 | 拒绝，提示「备份头里没有版本号」 |
| 版本小于 1 | 拒绝 |
| 版本大于 2 | 拒绝，提示「当前最高支持 v2；请先升级 App」 |

迁移只发生在内存里。旧备份恢复完成后，本机落盘、下一次导出、恢复前自动快照都按 v2 写。

### 界面与恢复

- `BackupSnapshot` 新增 `moduleCounts`、`sourceVersion`、`formatVersion`、`migrated`、`versionLabel`。旧的手工构造快照测试不传新字段，默认值仍是 v2。
- 恢复预览的元信息追加「格式 v1 → v2」或「格式 v2」。
- 读到旧格式时，预览额外显示一行：「这份备份写成 v1，已按 v2 兼容读取；恢复后按当前格式落盘。」
- `BackupService.restore` 统计恢复条数时优先读 `snapshot.moduleCounts[module.id]`，没有才回退旧的 `snapshot.counts[countKey]`。恢复前的勾选、覆盖、快照、失败回滚逻辑没有改。

### 测试

- `test/backup_test.dart` 从 13 项增加到 18 项，覆盖：v1 中文标签迁移与未知标签忽略；v1 无 counts 时按 prefs 重算并恢复；v3 未来版本拒绝；缺版本号拒绝；原有全量草稿测试补 v2 清单断言。
- `test/backup_ui_test.dart` 新增 1 项：旧格式恢复预览显示兼容提示。
- 新增 `test/backup_large_data_test.dart` 2 项：
  1. v2 往返：账本 5000 笔、错题 2000 道、工时 1200、专注 1500、体重训练 1200×2、便签 500、认知树 2000 节点、倒计时 800、计算器 1200、便签图 400、错题图 200。导出 zip 后加密写临时 `.xbk`，再 `BackupService.open` 解密，恢复到新的 mock prefs 与图片目录，逐键比对字符串、逐图比对字节。最新一轮约 3.2 秒，zip 458,101 B、加密后 458,155 B。
  2. v1 大规模迁移：5000 笔账本、2000 道错题、2000 节点认知树、150 张图片，按 v1 清单打包；迁移后计数正确，选择恢复账本后 5000 条完整、未选的工时保持原样。
- 大规模测试里 `trees` 不能直接字符串比对：恢复会按新图片目录重写路径，JSON 内外层转义也不同；测试改为解析后把图片 `p` 统一替换成文件名再比较。
- 全量 `flutter test` **451 项通过**，`flutter analyze lib test` No issues found。日志 `C:\dev\test40_final.log`、`C:\dev\analyze40_final.log`。

### 端上验收

用 `tool/make_legacy_backup.dart` 生成一份 852 B 的 v1 旧格式包（内含账本 2 笔、错题 1 道、认知树 1 个节点、便签图 1 张），推到 `/sdcard/Download/legacy_v1.xbk`，在模拟器 `emulator-5554` 上走完整恢复：

- 预览显示「来源：legacy_v1.xbk」「备份创建于 2026-11-14 09:00 · 格式 v1 → v2 · 798 B · 1 张图片」，并显示兼容读取说明。
- 九个模块计数为错题本 1、账本 2、认知树 1，其余 0。
- 点「覆盖并恢复」后提示「已按勾选恢复 10 项内容、1 张图片；未勾选的模块保持原样」，并生成 `恢复前快照-20261114-104333.xbk`。
- 重新启动后打开记账，列表确实出现「旧版第一笔」「旧版第二笔」两条记录。
- 截图：`C:\Users\zjf08\AppData\Local\Temp\flutter_shots\b40_preview.png`、`b40_done.png`、`b40_ledger.png`。

### 兼容边界

- v2 备份对 build39 及更老版本是前向不兼容的：旧版本会报版本不认识。这是格式升级的预期结果；当前没有做「另存为 v1」的降级导出，也没有在导出完成页提示旧版本打不开。
- 加密容器版本没有变，所以 build39 能解开 v2 文件的外壳，但会在 manifest 版本检查处拒绝，不会误读数据。
- 本次没有改 `pubspec.yaml` 的 `version`，仍是 `1.0.0+1`。

build40 最终包：`75,617,511 B` / SHA256 `A13C74B2148C72144B54C0B6523FF5B3162BFEC7D4396E8381DDFF86991948E7`，构建日志 `C:\dev\build40_final.log`。

<a id="sec-29"></a>
## 备份大文件响应修复（build40.1）

用户用一份 13.60 MB 的本机备份反馈：导出、解锁预览和恢复时界面像死机，转圈不刷新，只能干等。定位到的根因不是备份格式，而是计算位置：

- `BackupService.export` 在 UI isolate 里依次执行 `captureDraft → toZipBytes → BackupCrypto.encrypt`，PBKDF2-HMAC-SHA256 默认 100,000 次与 AES-256-GCM 整包加密都在主线程；
- `BackupService.open` 也在主线程执行 `BackupCrypto.decrypt` 与 `BackupSnapshot.fromZipBytes`；
- 主线程被占住时 Flutter 无法出帧，`_runBusy` 的转圈覆盖层自然也不动，用户看到的就是「停了很久」；
- 恢复链路还逐张图片 `writeAsBytes(..., flush: true)`，693 张小文件逐个 fsync 进一步拉长恢复时间。

### 修法

- `lib/backup/backup_service.dart` 引入 `dart:isolate`：`_captureInputs` 只在主线程取便签 / 错题目录与 prefs 原始值，`_packBackupInIsolate` 在后台 isolate 里读图片、构建草稿、zip、PBKDF2、AES-GCM，`_openBackupInIsolate` 在后台 isolate 里解密、解压、manifest 迁移与图片读取。
- 后台错误以 `{ok:false, kind, code, message}` 回传，主线程再重建 `BackupCryptoException` / `BackupException`，错误文案与原链路一致。
- `lib/backup/backup_snapshot.dart` 新增 `buildBackupDraftFromValues`，接收可跨 isolate 传递的 prefs 原始值 `Map`；`buildBackupDraft` 改为先取原始值再转发。
- 图片条目按体积分流：≥ 4 KB 的图片走 ZIP store（`ArchiveFile.compress = false`），小于 4 KB 的仍 deflate。大图通常是 JPEG / PNG，本身已压缩，再 deflate 只会白烧 CPU；小图 deflate 成本低，压一下能明显减小包体，也避免测试里的小图把 zip 撑大。
- `BackupCrypto.encrypt` 组装「头 + 密文」从 `Uint8List.fromList([...header, ...encrypted])` 改成预分配 `Uint8List` 后 `setRange`，少一次 14 MB 级 List 展开与复制。
- `lib/backup/backup_page.dart` 的覆盖层按操作显示「导出中 / 解锁备份中 / 恢复备份中，先别离开这一页」，并每秒追加「已等待 N 秒」；计时器在 `dispose` 与 `_runBusy` 结束都会取消。
- `BackupService.restore` 写便签图 / 错题图去掉逐张 `flush: true`；`.xbk` 文件本身的 `flush: true` 保留，仍保证备份文件落稳。

### 测试

- `test/backup_test.dart` 18 项、`test/backup_ui_test.dart` 3 项、`test/backup_large_data_test.dart` 2 项全部通过；大规模往返仍是 5000 笔账本 / 2000 道错题 / 600 张图片。
- 全量 `flutter test` **451 项通过**，日志 `C:\dev\test40_1_final.log`；`flutter analyze lib test` No issues found；`dart analyze tool` 也通过。
- release 构建日志 `C:\dev\build40_1_final.log`，最终 APK 见本节末尾。

### 端上复测

压力包 `build40_stress_13mb.xbk` 用 `tool/make_stress_backup.dart` 生成：14,281,826 B、693 张 20 KB 随机图片、口令 `stress123`，推到 `/sdcard/Download/stress_13mb.xbk`。在 `emulator-5554` 上：

- 解锁预览：覆盖层显示「解锁备份中，先别离开这一页」，0.5 秒间隔两张截图的 SHA256 不同（`F29870A9...` 与 `59C7C6A5...`），转圈在动、UI 没有冻结；约 9.4 秒时仍在解锁，再等约 4 秒出现预览「来源：stress_13mb.xbk / 格式 v2 · 13.62 MB · 693 张图片 / 便签 693 项」。
- 恢复：点「覆盖并恢复」后提示「已按勾选恢复 10 项内容、693 张图片」，生成 `恢复前快照-20261114-110702.xbk`；恢复期间 0.7 秒间隔两张截图哈希不同（`58E1DA8B...` 与 `2D06459C...`）。
- 导出：恢复后本机变 706 张图片，再导出一份 14.67 MB 备份；从点「生成并分享」到系统分享面板出现约 16 秒（含截图与 2 秒轮询开销），期间 0.8 秒间隔两张截图哈希不同（`487ABC4D...` 与 `984B3C38...`），覆盖层持续显示「导出中」。
- 结论：界面假死已消除，转圈与计时都在走；但 693 张图、14 MB 级的解锁 / 导出在模拟器上仍是十几秒级，属于「不冻结但偏慢」，不是「秒开」。

### 剩余瓶颈

- 主要耗时是 PBKDF2 100,000 次、纯 Dart AES-256-GCM 对 14 MB 整包加解密、706 个 zip 条目的 CRC / 编码，以及导出时写 `cache/exports` 与 `filesDir/backups` 两份 14 MB 文件；这些都不在 UI isolate，界面能继续出帧，但总时长仍受 CPU 与磁盘限制。
- 当前只有按操作命名的转圈与秒数，没有分阶段进度条（读取图片 / 压缩 / 派生密钥 / 加密 / 写盘），也没有把总时长预估写给用户。
- 降低 PBKDF2 次数能换时间，但会削弱口令暴力破解成本，本轮没有动安全参数；换原生 AES 或增量流式加密需要改容器读写方式，也未做。

build40.1 最终包：`75,666,663 B` / SHA256 `0C962DE7D23C27BC595182F6B0F468C546003DF7695879088A5B2B30B15617B6`，构建日志 `C:\dev\build40_1_final.log`。

<a id="sec-30"></a>
## 备份处理分阶段进度（build40.2）

build40.1 已把备份的计算移出 UI isolate，界面不再冻结，但 14 MB 级备份仍要十几秒，覆盖层只有「导出中 / 解锁备份中 / 恢复备份中」和秒数，用户无法判断当前卡在读取、压缩、派生密钥还是加密。

### 实现

- `lib/backup/backup_service.dart` 新增 `BackupProgress(stage, {done, total})` 与 `BackupProgressListener`；`export`、`snapshotBeforeRestore`、`open`、`restore` 都增加可选 `onProgress`。
- 后台 isolate 通过 `SendPort` 回传阶段字符串；主线程用 `ReceivePort` 监听，统一转换成 `BackupProgress`。阶段包括 `reading`、`packing`、`encrypting`、`writing`、`storing`、`done`、`decrypting`、`unpacking`、`restoringImages`、`restoringSettings`。
- `restore` 写回图片前报 `restoringImages`，`done:0,total:<图片总数>`，之后每写 25 张或写到末尾再报一次；写完报 `restoringSettings` 与 `done`，因此恢复阶段有确定的总数与进度条。
- `lib/backup/backup_page.dart` 的覆盖层改成两到三行：第一行操作名、秒数；第二行阶段名；恢复图片时第三行「写回图片 N/M」与 `LinearProgressIndicator`。
- 恢复前的自动快照单独加「保存恢复前快照」前缀，避免把快照加密误读成正在恢复的备份在加密。

### 设备复测中发现并修掉的回归

第一次 build40.2 在 `emulator-5554` 上导出 14.91 MB 备份时直接报：

```text
Invalid argument(s): Illegal argument in isolate message: object is unsendable -
Library:'dart:isolate' Class: _Timer
<- Instance of '_BackupPageState'
<- _BackupPageState._onBackupProgress
<- _runWithProgress.<anonymous closure>
```

根因不是阶段数据本身，而是 `Isolate.run` 的闭包词法上下文。闭包虽然只引用 `SendPort`，但它在 `_runWithProgress` 里创建，上下文仍带着 `onProgress`；`onProgress` 又捕获 `_BackupPageState` 和页面的 `Timer`，于是整个页面状态被塞进 isolate 消息。

修法：

- 把 `Isolate.run` 移到只接收 `job` 与 `progress` 的顶层 `_spawnInIsolate`，闭包上下文不再包含 `onProgress`。
- 在 `_makePackJob(inputs, password)` / `_makeOpenJob(bytes, password)` 里创建 job，job 只捕获可发送的目录值、prefs Map、密码与 `Uint8List`。
- `onProgress` 只留在主线程的 `port.listen` 监听器里。
- `test/backup_test.dart` 的 `open` 测试加入 `Timer unsendableGuard`，让 `onProgress` 引用它，模拟页面状态被闭包捕获；修复后测试通过，能拦住同类回归。

### 测试与端上复测

- `test/backup_test.dart` 14 项通过；断言 `open` 必须收到 `decrypting / unpacking / done`，`restore` 必须收到总数为 3 的 `restoringImages` 与 `restoringSettings`。
- 全量 `flutter test` **451 项通过**，日志 `C:\dev\test40_2_final_b.log`；`flutter analyze lib test` No issues found。
- release 构建日志 `C:\dev\build40_2_final.log`，最终 APK 见本节末尾。
- 在模拟器上导出本机 14.90 MB / 706 张图片的备份：覆盖层依次显示「导出中 · 已等待 1 秒 / 压缩打包」「已等待 7 秒 / 派生密钥并加密」「已等待 14 秒 / 派生密钥并加密」，随后出现「备份已生成」；全程约 18 秒，没有 unsendable 报错。
- 解锁 `stress_13mb.xbk`（14,281,826 B / 693 张图）：覆盖层显示「解锁备份中 / 解密备份」，约 8 秒后出现恢复预览；预览显示格式 v2、13.62 MB、693 张图片。
- 恢复同一压力包：前段显示「恢复备份中 / 保存恢复前快照 · 派生密钥并加密」，随后切到「写回图片 75/693」「250/693」「425/693」与进度条，约 24 秒完成；完成弹层显示「已按勾选恢复 10 项内容、693 张图片」，并生成 `恢复前快照-20261114-115924.xbk`。
- 截图：`b402final_export_*.png`（最终包导出阶段）、`b402b_open_*.png`（解锁阶段）、`b402b_restore_19.png` / `b402b_restore_20.png` / `b402b_restore_21.png`（写回图片进度）、`b402b_restore_25.png`（恢复完成）。

### 边界

- 阶段是「阶段名 + 恢复图片张数」，不是剩余时间预估；PBKDF2 与 AES 仍合并为 `encrypting`，没有拆成两个子阶段。
- 解锁解包仍只有 `decrypting / unpacking` 两个阶段名，没有逐图读取进度；逐图读取在 `BackupSnapshot.fromZipBytes` 内，当前没有改它的签名。
- 以上耗时都在模拟器 `emulator-5554` 上测得，未在真机复测；真机的 CPU、闪存和后台压力不同，不能直接把 18 秒 / 24 秒当成所有设备的上限。
- 没有改 `pubspec.yaml` 的 `version`，仍是 `1.0.0+1`。

build40.2 最终包：`75,666,663 B` / SHA256 `BE715D5BBD31D4D91E2232528C7A5996373CED1687F5FD28A53A6D00D0D903A7`，构建日志 `C:\dev\build40_2_final.log`。

<a id="sec-31"></a>
## 版本控制（2026-11-14 补）

`backup_page.dart` 被整文件覆盖后，工程一度没有任何可回滚的副本。事后补齐：

- `C:\dev\StudyAppFlutter` 已初始化为 git 仓库，首个基线提交 `cbcd00d`（`build37: 备份管理收口，重建备份页并建立版本基线`），标签 `build37`。
- build38 选择性恢复：代码提交 `e085ce8`（`build38: 备份恢复支持按模块勾选`，7 个文件，+797/-124）；发布标签 `build38` 打在本轮文档收尾提交上，源码快照从该标签导出。
- build38 源码快照：`C:\dev\StudyAppFlutter_snapshots\build38-source-20261114-173843.zip`，1,036,626 B，SHA256 `98C3DEC31577CE93E01BDA9C68306EB2B9114E078459C99EC4692CB90815C2CB`；桌面副本 `C:\Users\zjf08\Desktop\项目\寻烬工具箱-build38-源码快照.zip` 同大小同哈希。
- build39 四类导出与搜索直达：代码提交 `dbfaffb`（`build39: 四类数据导出与搜索直达条目`，26 个文件，+1024/-125）；本轮新增 `lib/export/` 三个文件与 `lib/mistake/data/mistake_export.dart`，改造既有三个 exporter、八个搜索收集器、七个模块路由与五个详情定位页。
- build39 文档提交 `ede189c`（`build39: README 补数据导出与搜索直达`），发布标签 `build39` 指向该提交，源码快照从标签导出。
- build39 源码快照：`C:\dev\StudyAppFlutter_snapshots\build39-source-20261114-1035.zip`，1,051,183 B，SHA256 `C3363C3BE96344A1A4A00827D2A46A53A8D0A5464335062070FF9509E777F8EB`；桌面副本 `C:\Users\zjf08\Desktop\项目\寻烬工具箱-build39-源码快照.zip` 同大小同哈希。
- build40 备份格式 v2 与旧备份迁移：代码提交 `8a1c629`（12 个文件，+900/-25），新增 `lib/backup/backup_format.dart`、`backup_version.dart`、`backup_exception.dart`、`test/backup_large_data_test.dart`、`tool/make_legacy_backup.dart`，改造快照模型、恢复计数、预览元信息与旧格式提示。
- build40 文档提交 `18a05e5`（`build40: README 补备份格式迁移与大数据演练`），发布标签 `build40` 指向该提交。
- build40 源码快照：`C:\dev\StudyAppFlutter_snapshots\build40-source-20261114-1851.zip`，1,064,083 B，SHA256 `BA50D88F0462D673D7E2B38AAB222F9C0D3461754CF79B2AD52D36551A85EFD8`；桌面副本 `C:\Users\zjf08\Desktop\项目\寻烬工具箱-build40-源码快照.zip` 同大小同哈希。
- build40.1 备份大文件响应修复：代码提交 `0e7128f`（`build40.1: 备份大文件处理移出 UI isolate`，5 个文件，+295/-24），新增 `tool/make_stress_backup.dart`，改造备份服务、快照 zip、加密缓冲与备份页覆盖层计时。
- build40.1 文档提交 `ddcf8c5`（`build40.1: README 补备份大文件响应修复`），发布标签 `build40.1` 指向该提交。
- build40.1 源码快照：`C:\dev\StudyAppFlutter_snapshots\build40.1-source-20261114-1921.zip`，1,069,754 B，SHA256 `C968718D50C454C0D5004762D1CD6E9F706FAA1222DE7144B56831B17AC8F1E5`；桌面副本 `C:\Users\zjf08\Desktop\项目\寻烬工具箱-build40.1-源码快照.zip` 同大小同哈希。
- build40.2 备份分阶段进度：实现提交 `9936eda`（`build40.2: 备份处理分阶段进度`，3 个文件，+218/-28）；设备复测发现 isolate 闭包捕获页面状态后，修复提交 `5ca881f`（`build40.2: 修复 isolate 闭包捕获页面状态并区分恢复前快照阶段`，3 个文件，+31/-11）。新增 `BackupProgress` / `BackupProgressListener`、`SendPort` 阶段回传、`_spawnInIsolate` 与 job 构造隔离、覆盖层阶段文案和恢复图片计数进度条。
- build40.2 文档提交 `0680c10`（`build40.2: README 补分阶段进度与 isolate 闭包修复`），发布标签 `build40.2` 指向该提交。
- build40.2 源码快照：`C:\dev\StudyAppFlutter_snapshots\build40.2-source-20261114-1206.zip`，1,074,114 B，SHA256 `1AC95D49496FC40CF6E5008359EF3895BB04E9FEFA27118942E7D05568B40483`；桌面副本 `C:\Users\zjf08\Desktop\项目\寻烬工具箱-build40.2-源码快照.zip` 同大小同哈希。
- `.gitignore` 已排除 `build/`、`android/build/`、`.dart_tool/`、`.idea/`、APK / AAB / `.xbk`、签名文件与 `local.properties`；提交只含源码、测试、资源和文档。
- 根目录新增 `AGENTS.md`，写明硬规则：超过 200 行的文件禁止整文件 `Write`，只能 `Read` 后 `Edit`；每完成一个可编译、测试通过的小步立即提交；发版后打标签。
- `.githooks/pre-commit` 已启用：已跟踪的 `.dart` / `.kt` 文件超过 200 行，提交时行数少于原来的 60%，直接拒绝提交。已在临时仓库实测，300 行截成 50 行时提交被拦下并输出 `BLOCKED: possible truncation`。
- 每次发版额外用 `git archive` 在工程外留一份源码压缩包，目录 `C:\dev\StudyAppFlutter_snapshots`，防止本地 `.git` 损坏。
- 回滚方式：`git restore --source=<commit> -- <path>`，或 `git checkout <commit> -- <path>`。未提交的现场不要用 `git reset --hard` 或 `git clean -fd` 清掉。

<a id="sec-32"></a>
## 编译与安装

```powershell
$env:FLUTTER_STORAGE_BASE_URL = "https://storage.flutter-io.cn"
$env:PUB_HOSTED_URL = "https://pub.flutter-io.cn"
$env:JAVA_HOME = "C:\jdk17"
flutter pub get
flutter build apk --release   # 71.9 MB，可直接装机
flutter build apk --debug     # 165 MB，含三套 ABI 的调试引擎，仅调试用
```

产物：`build\app\outputs\flutter-apk\app-release.apk`（交付用）/ `app-debug.apk`。

当前交付包（含「倒计时与纪念日」这版 + 「模式与日期打架」修复 + 提醒自检、时刻写法、划掉后台仍能响 + 列表页视觉精简与手动排序改弹簧拖拽 + 第 5 模块「极简便签」+ 记账「导入微信账单」与「统计四口径 / Top 商户 / 碎笔 / 已退款角标 / 预算按真实消费 / 月年双视图与整页月份区间、区间可手选起止月并记忆 / 分类商户下钻 / 下钻跳流水列表且列表页自己也能筛区间」+ 本轮五项「同环比 / 商户名归一 / 固定支出自动识别与自定义并走原生每月提醒 / 备份与数据提醒 / 分类预算按『月预算 × 月数』在区间和年视图下给上限」+ 「固定支出识别条件可调」+ build28「分类规则记忆」+ build29「工时与工资 / 学习专注 / 体重与训练」三个新模块 + build30「三模块备份 / 恢复 + 工时记到账本可选账户与日期」+ build31「专注后台计时 + 一轮结束提醒」+ build32「番茄休息段 + 两档提醒 + 通知直达专注页」+ build33「全局搜索 + 今日复盘」+ build34「错题本」+ build35「全量加密备份与迁移」+ build36「备份保留与恢复前快照」+ build37「备份管理收口」+ build37.1「换肤滚动闪跳修复」+ build38「选择性恢复（按模块勾选）」+ build39「四类数据 CSV / JSON 导出与搜索直达条目」+ build40「备份格式 v2 与旧备份迁移」+ build40.1「备份大文件处理移出 UI isolate」+ build40.2「备份分阶段进度与 isolate 闭包修复」）：75,666,663 B（约 72.2 MB），SHA256 `BE715D5BBD31D4D91E2232528C7A5996373CED1687F5FD28A53A6D00D0D903A7`。桌面副本在 `C:\Users\zjf08\Desktop\项目\寻烬工具箱-Flutter版.apk`（同一份字节，哈希一致）。体积从 67,929,211 B 到 69,977,919 B（`excel` 及其 `archive` / `xml` / `petitparser` 依赖占绝大部分，后几步只新增纯 Dart 逻辑几乎不涨），到 70,600,627 B（`LedgerAlarms.kt` 与新 receiver、通知渠道、图标，加上同环比 / 固定支出 / 分类预算三块 UI），到 70,911,923 B（识别条件面板的五个 Slider 与弹层文案，+311,296 B），到 70,944,923 B（分类规则记忆：规则面板、明细里的「改分类」按钮、导入预览的新一行，+33,000 B），到 71,600,847 B（build29 三个新模块：共用组件 `module_ui.dart` + 三个模块共 15 个 Dart 文件 + 主页三张卡，+656,000 B；三个模块都是纯 Dart 逻辑与自绘折线，没引任何新依赖，涨的部分主要是界面代码与图标字形），到 71,617,231 B（build30 备份与记账选项：新增 `module_backup.dart`、三个页面的入口与两处文案，+16,384 B；只复用已有的 `transfer` 通道，没引新依赖），到 71,781,847 B（build31 关注专注后台计时：`FocusAlarms.kt`（含两个 receiver）+ 新通知图标 + 可替换时钟与这一轮的存储 + 设置里一行自检，+164,616 B）。build32 也是 71,781,847 B（番茄休息段与两档提醒：多一个通知渠道、`silent` 贯穿原生链路、`route_focus` 深链与设置里两行开关，代码只是替换与增删，字节数恰好与 build31 相同，哈希不同）；到 71,929,547 B（build33 全局搜索 + 今日复盘：`lib/search/` 新增四个 Dart 文件（索引收集、分词匹配、今日汇总、两个页面）+ 首页加一个搜索按钮 + 「记录」Tab 换成今日复盘，+147,700 B；只读现有 store，没引新依赖、没动原生）；到 72,536,527 B（build34 错题本：`lib/mistake/` 13 个 Dart 文件（模型、排期、存储、原生桥、提醒、图片占用、裁剪 / 录入 / 首页 / 重做 / 统计五个页面、路由、缩略图）+ `MistakeAlarms.kt` 与 `MainActivity` 的图片 / zip / 深链 + `androidx.exifinterface` 依赖 + 首页第九张卡与搜索 / 今日接入，+606,980 B；其中 exifinterface 与新增通知图标、Kotlin 代码占一部分，页面代码占大头）；到 75,174,739 B（build35 全量加密备份：`lib/backup/` 4 个 Dart 文件 + 显式 `pointycastle` / `archive` 依赖 + 原生 `saveToDownloads` 与 `noteImagesDir` 通道 + 备份页与「我的」入口，+2,638,212 B；涨的主要是 `pointycastle` 的密码学实现与备份页 UI）。到 75,404,079 B（build36 备份保留与恢复前快照：新增 `lib/backup/backup_store.dart`、导出双写 `filesDir/backups`、恢复前自动快照、本机备份列表与管理弹层、原生 `backupsDir` 通道，+229,340 B；没有新增第三方依赖）。到 75,469,983 B（build37 备份管理收口：`backup_store.dart` 重写元数据 / 保留策略 / 单份锁定 / 容量清理 / `clearAll`，`backup_page.dart` 重建页面与保留设置、锁定解锁、清空全部、超限提示，+65,904 B；没有新增第三方依赖）。到 75,437,215 B（build38 选择性恢复：新增 `backup_modules.dart`、`restore_scope_dialog.dart`，改造 `backup_service.dart` 的 `restore` / `applyPrefs` 与备份页预览、完成弹层，-32,768 B；没有新增第三方依赖，体积略降来自备份页旧预览代码被新对话框替换）。到 75,617,511 B（build39 四类导出与搜索直达：新增 `lib/export/` 三个文件、`mistake_export.dart`、导出页与「我的」入口，八个搜索收集器补条目 id，七个模块路由与五个详情定位页改造，+180,296 B；没有新增第三方依赖，涨的主要是导出页与各模块定位代码）。


本机踩过的坑（换机器/重装环境时会再遇到）：

- `android\gradle\wrapper\gradle-wrapper.properties` 默认指向 `services.gradle.org`，国内下载会卡在 0 字节；本项目已改成 `file:///C:/dev/gradle-9.3.1-bin.zip`（腾讯镜像下的 Gradle 9.3.1 分发包）。换机器时要么改回官方地址，要么按同样方式指向本地 zip。
- Flutter 模板 `gradle.properties` 默认 `-Xmx8G`，空闲内存不足时 Gradle 会停在「waiting for memory」；已降到 `-Xmx1536m`。
- 若上一次构建被强杀，残留的 Gradle 守护进程会占住 `android\.gradle\noVersion\buildLogic.lock`，报 `Timeout waiting to lock build logic queue`。清掉所有 `java` 进程再构建即可。
- 工程放在含中文的路径下时，`gradle.properties` 需要 `android.overridePathCheck=true`（已加）。
- 依赖走 `dl.google.com` 很慢，`settings.gradle.kts` 与根 `build.gradle.kts` 已前置阿里云 maven 镜像（google / central / gradle-plugin），官方仓库留兜底。加镜像后首次构建从「十几分钟空转」降到秒级增量。
- `flutter_quill` 的间接依赖 `flutter_keyboard_visibility_temp_fork` 自带一份旧式 `android/build.gradle`（`buildscript { classpath 'com.android.tools.build:gradle:7.4.2' }`），本机直连 maven 超时会连带报「'kotlin-android' plugin requires one of the Android Gradle plugins」。做法是把整包 vendor 进 `third_party/flutter_keyboard_visibility_temp_fork`（删掉 `example/`、`test/` 与自带的 `analysis_options.yaml`），**只把 `android/build.gradle` 改写成无 buildscript 的 `com.android.library` + `compileSdk = flutter.compileSdkVersion`**，让 classpath 交给根工程；`pubspec.yaml` 里用
  ```yaml
  dependency_overrides:
    flutter_keyboard_visibility_temp_fork:
      path: third_party/flutter_keyboard_visibility_temp_fork
  ```
  指过去。`analysis_options.yaml` 的 `analyzer.exclude` 已经把 `third_party/**` 排除，本工程的 `flutter analyze` 仍是 No issues。

<a id="sec-33"></a>
## 验收状态

静态与自动化：

- `flutter analyze lib test`：No issues found；build39 最终日志 `C:\dev\analyze39_final.log`（build38 为 `C:\dev\analyze38_final.log`，build37 为 `C:\dev\analyze37_final.log`）；
- `flutter test`：**444 项全部通过**（build39 在 build38 的 440 项之上又加 4 项：`test/mistake_export_test.dart` 2 项错题 CSV / JSON 导出，`test/data_export_page_test.dart` 1 项导出页 widget，`test/search_test.dart` 1 项条目 id；build38 在 build37.1 的 433 项之上又加 7 项：`test/backup_test.dart` 6 项选择性恢复，`test/backup_ui_test.dart` 1 项恢复范围对话框；build37 在 build36 的 429 项之上又加 3 项：保留设置写入并按新份数清理且 `clearAll` 返回实际删除数；锁定项跳过份数轮换与容量清理、解锁后恢复参与、`clearAll` 连锁定一起删；总容量上限至少留 1 份。build36 在 build35 的 426 项之上又加 3 项：`test/backup_store_test.dart` 验证手动 7 份只留 5、自动 5 份只留 3 且总数 8；同一秒重复保存不覆盖且 `-2` 可解析、删除只删指定一份；同一秒连续 4 份快照时 `-2/-3/-4` 排序正确、先写不清理保留 4 份、清理后留最新 3 份。build35 在 build34 的 421 项之上又加 5 项：`test/backup_test.dart` 4 项——口令容器 roundtrip 与头部结构、错口令 / 翻转密文抛异常、九模块计数与图片进包及恢复后路径改写、错口令拒绝与正确口令预览；`test/backup_ui_test.dart` 1 项——页面写全九模块、口令过短 / 两次不一致被拦、导出与恢复两个入口、关闭弹层回页。build34 在 build33 的 406 项之上又加 15 项：`test/mistake_test.dart` 10 项——三天后首次到期、两次会了进掌握、还错退回三天且错误次数 +1、掌握后重新练一轮、标题缺省、到期队列顺序、科目与错因统计、重做日志与本周统计、备份整体替换且 `reminderOn=false`、坏备份抛 `FormatException` 不清空、反复错排序；`test/mistake_ui_test.dart` 5 项——空态到录入一道且纯文字题不出现「图片缺失」、遮答案翻开会了进一周后、还错退回三天且错误次数 +1、首页第九张卡进入、错题接进全局搜索与今日复盘。build33 在 build32 的 397 项之上又加 9 项：`test/search_test.dart` 的索引汇总——八个模块都进索引、认知树正文是纯文本；匹配规则——标题优先、空格分词全中、空查询不返回、大小写不敏感；今日口径——汇总值、只收当天且时间线正序、空的一天；页面——搜索页输入后出结果并点开详情、今日复盘页渲染汇总与流水。build32 在 build31 的 391 项之上又加 6 项：`test/focus_test.dart` 的「番茄休息段与提醒口径」一组——两个开关落盘与旧备份默认、跑满自动进休息并可跳过、提前结束不进休息、关掉开关只停一轮、休息段后台过点回来归位、只震动时测试提醒带 `vibrateOnly`；build31 在 build30 的 384 项之上又加 7 项：`test/focus_test.dart` 的 `FocusRun` 剩余/暂停/继续/JSON、这一轮单独落盘且不进备份、界面里「开始落盘 + 排原生闹钟 / 暂停撤销」「锁屏跑完补记整轮」「设置里的测试提醒」；build30 新增 9 项：`test/module_backup_test.dart` 8 项（备份抬头与 `data` 段、同模块恢复、跨模块拦截并报归属、裸 store JSON 兼容、非 JSON 报结构错误、三个模块各自的「导出外壳 → 清空 → 恢复」往返）+ `test/work_test.dart` 1 项（记到账本弹层能选账户与日期，选「今天」后写入的流水账户 / 分类 / 日期 / 标签都对）；build29 新增 `test/work_test.dart` 15 项、`test/focus_test.dart` 16 项、`test/fit_test.dart` 12 项）。build28 那一批新增：`test/ledger_rules_test.dart` 10 项：学习按归一存、前缀变体命中、只学支出 / 空备注不学、规则指向的分类删掉后不命中、规则落盘后重新 load 仍在、备份带规则且清空后可恢复、`countRuleableEntries` 与 `applyCategoryRulesToEntries` 真改分类且改完一致、导入优先规则（记住「中国电信 → 娱乐」后导入不再走关键词，`ruledCount == 1`，没记过的莲洁超市仍按关键词落在日用）、widget：明细点「改分类」后 store 里记住且那笔分类变了、widget：设置页显示「已记住 1 家商户」并在面板里点行删除；另含第 5 模块便签 21 项、记账账单导入 10 项、记账口径拆分 12 项、`test/ledger_fixed_test.dart` 25 项，详见上文「极简便签」「账单导入」「固定支出」「同环比」「分类规则记忆」）。`ledger_fixed_test.dart` 覆盖：行政区前缀与前缀后不足 3 字不剥、公司后缀只削尾部且两轮以内、包含关系合并、4 字以下不当别名、`canonicalMap` 与 `of()` 两遍扫描的聚合、`merchantMatches` 等号与双向包含、`deltaText` 五种输出（含 `3999 / 4000` 才算持平）、`detect` 正样本与四个负样本（缺月 / 波动大 / 笔数多 / 太久没出现）、手动标记绕过阈值、手动排除永不出现、别名连续性（同一店两种写法仍算连续）、识别条件放宽后原本被挡住的商户能认出来（维修店 1000 / 1500 / 2000，波动 62.5%，默认 10% 不认、给到 100% 认出来且 `monthlyCents == 1500`）、收紧后原本认得出的不认（电信要 4 个月就不认）、五个条件落盘（`load(force: true)` 后 2 / 60 / 40 / 12 / 4）与 `resetFixedRules` 回默认、备份带上识别条件且恢复后仍是 5 / 80、`nextReminderDates` 三条（跨年、提醒日超出当月天数、下月同日）、备份提醒两条（从没备份要提醒 / 备份后 30 天内不提醒）、统计页六条（同环比三处文案、固定支出卡与设置面板勾选、打开识别条件面板后五条滑杆都在且把波动右拖 400px 能认出「某维修店」、区间分类预算按「月预算 × 月数」、Top 商户下钻把别名商户的流水一起列出、备份提示条点「稍后」收起）。`test/ledger_breakdown_test.dart` 里碎笔首名断言从 `吉水县莲洁超市` 改成归一后的 `莲洁超市`。
口径拆分 12 项覆盖：四口径数值（真实消费剔掉人情与已退款原单、资金搬运单列、区间外条目不计）、碎笔只认 5 元以下且按备注首段归商户、统计页渲染三张新卡并能展开/收起、分类与商户下钻只见本区间本项流水（别的分类、区间外的流水都不进列表）、区间筛选作用于整页（近 3 个月时概览与真实消费同步变、箭头平移窗口金额跟着变、区间预算块标题带月数）、手选起止月（3–9 月固定窗口、趋势点数按 7 个月）、记住上次区间（重开页面仍沿用跨度）、备份带上视图偏好并可恢复、主页预算按真实消费算（人情与退款原单不占额度、预算提示文案正确）、区间预算按月累计（3 个月上限 = 月预算 × 3，已用/剩余/月均逐项给出）、流水列表带区间进来只见区间内且沿用分类与商户条件（概览合计跟着筛、箭头整段平移后窗口外的行消失）、从统计页下钻点「在流水列表里看」能落到同一区间。账单导入 10 项里另有一条跨账本用例：别的账本导过同一份账单，新账本仍能导进来；同账本二次导入才跳过。其中 105 项（税务引擎 35 项、计算页交互 3 项、导出 4 项，其余为树 / 便签 / 主题 / 导入导出。税务 35 项覆盖：小规模起征点内免普票但专票照缴、超起征点全额计税、3% 减按 1%、一般纳税人留抵结转、附加税费减半与城建三档、小微 5% 与一般 25% 与高新 15%、超 300 万警示、经营所得五级累进、工资七级累进与年终奖单独/合并比选、按月累计预扣五例（首月 1 万 → 150、累计 3 万已预缴 600 → 300、累计跨 20% 档 → 5,080、按月扣社保与赡养 → 150、已预缴为 0 给补扣警示）、劳务 800 与 20% 两档减除、印花税 11 税目与证券交易不减半、利润六项指标、保本销量与边际贡献为负、双方案差额、三个反向测算、金额格式化与解析；计算页 3 项覆盖：改一个数字摘要条立刻变、明细层里能看到保本营收、单位售价低于变动成本出警示、切一般纳税人后小规模字段消失且进项字段出现；导出 4 项覆盖：CSV 带 BOM 与七列表头、参数与结果逐行落表（结果按原参数重算）、引号转义不切坏列、纯文本含免责与算式、未知计算器 id 不抛异常）；
- `flutter test` 原有 63 项（仓库初始化、主页三 Tab 与入口卡、点按钮 880ms 仍浅色 / 900ms 后深色、扩散中两套同构内容叠放且只有一层圆形裁剪、日月只有旋转、逐帧只有一个图元、扩散中连点只提交一次、图标与扩散同帧起跑且 900ms 转满 180°、认知树根层与进入文件夹、新建文件夹全流程无断言、长按节点二次确认后删除、空文件夹引导弹窗三按钮同排一行、我的页排布齐全、切深色后整页底色换成深色 token、换种子后整页配色跟着换且选中态跟着走、换种子后主页/玻璃栏/认知树一起换色、「系统默认」跟随系统亮度；便签部分另有 NoteDoc↔Delta 互转、整篇编辑器跨段改样式、编辑控制器的图片块增删改、样式动作、中文选区菜单文案、点空白落光标六组；树导入导出 16 项：往返逐字段比对、图片改写成新路径、不带图片时正文一字节不动、两次导入 id 不撞、裸节点数组 / 裸树对象 / 陌生 schema / 高版本 / 非 JSON / 超过 200 层 / 坏 base64 各自的处理）；
- 测试视口固定为真机尺寸（1080×2400 / dpr 2.625），否则测试默认的 800×600 宽屏会掩盖窄屏折行问题；
- 启动图标直接复用原生版的 `mipmap-*` PNG、`mipmap-anydpi-v26` 自适应图标与 `ic_launcher_foreground.png`，底色 `#FF11141D`。

端上（模拟器 Medium_Phone_API_37.0，1080×2400）逐项走查（模拟器里保留着那份 531 笔真实账单导入的数据，作为复测基线，刻意不清；桌面交付包不含这些数据）：

| 项 | 结果 |
| --- | --- |
| 主页浅色态（标题栏 / 入口卡 / 玻璃栏胶囊） | 通过 |
| 点主题按钮 → 圆形扩散 → 深色 | 通过，中途帧可见圆心在按钮、最远角（左下）最后被覆盖 |
| `flutter.theme_mode=dark` 落库、杀进程重进仍深色 | 通过 |
| 三 Tab 切换、胶囊回弹 | 通过 |
| 认知树主页（搜索栏 / 空态 / FAB） | 通过 |
| 新建文件夹 → 卡片出现 | 通过 |
| 进文件夹 → 空目录引导弹窗（三按钮一行） | 通过 |
| 弹窗内新建便签 → 文件列表出现 | 通过 |
| 便签页输入内容 → 返回 → 重进仍在 | 通过（自动保存生效） |
| 便签页删除 → 文件夹变空态 | 通过 |
| 文件夹页房子图标 → 回到认知树主页 | 通过 |
| 深色下的认知树 / 文件夹页 / 设置弹层 | 通过 |
| 「我的」配色板：三档分段 / 6 色点 / 通知列表 / 主按钮 | 通过（360dp 宽下一屏放下） |
| 切「浅色」「深色」→ 整页 token 跟着换 | 通过 |
| 点绿色种子 → 整页换绿、选中环与对勾移到绿点 | 通过（修掉了 const 子组件不重建导致选中态不更新的问题） |
| 重启后档位与种子色仍生效 | 通过（`theme_mode=system` / `theme_seed` 落库） |
| release 包安装运行、换肤、进树 | 通过 |
| 便签页进页 chip 藏在置顶栏后、下拉露出、上滑缩回 | 通过（两条分界线都已删） |
| 点正文空白段弹键盘 → 工具条贴键盘上沿 | 通过 |
| 点「文字」展开格式排，H1 / 粗体选中态正确 | 通过 |
| H1 段落字号变大加粗、开粗体后新输入的字也粗、字数即时 +4 | 通过 |
| 拍照（系统相机 + FileProvider）→ 照片成图片块 → 返回重进仍在 | 通过 |
| 图片块点击全屏预览、长按「查看大图 / 替换图片 / 删除图片」 | 通过（长按弹层） |
| 长按选中文字弹出中文「剪切 / 复制 / 粘贴 / 全选」 | 通过（语义树与 widget 测试双验证） |
| 点正文里的网址不再直接跳转，选中后菜单出现「跳转浏览器 / 复制链接」 | 通过 |
| 置顶栏分享图标 → 「以文字形式分享」/「以图片形式分享」 | 通过 |
| 以图片形式分享：预览页长图 → 分享面板收到 PNG | 通过 |
| 从相册选图 | 通过（Android 系统相片选择器，选中后照片进正文、随页保存） |
| 整篇编辑器：跨段落全选 → B / H1 一次套到多段 | 通过（三段落一起变粗、一起变大标题） |
| 引用（左竖线）跨段生效，退出重进仍在 | 通过（落盘 `"s":{"q":1}`） |
| 长按链接 → 中文动作层「打开链接 / 复制链接」→ 点打开才拉起浏览器 | 通过（Chrome 被拉起，返回后停在原页） |
| 点链接本体不跳浏览器，只落光标 | 通过（焦点仍在 App 内） |
| 图片长按「删除图片」→ 前后文字接回原样 | 通过 |
| 两张图片紧邻时删掉其中一张，另一张仍在（不再连带删除） | 通过（T1 与 IMG2 各复现一次：删前后图内容不同，说明只掉了一颗 embed） |
| 独占一行的图片删掉后不留空行 | 通过（widget 测试断言 blocks 减 1、文本拼成 `前面\|后面`） |
| 无序圆点 / 有序 `1.` 与正文同一水平线、右侧离正文 5dp | 通过（自绘符号锁在第一行行盒内，`CustomPaint` 与测量共用同一个 `TextPainter`；模拟器 1080×2400 复测：font_scale 1.0 圆点中心 604 对首行墨迹中心 602.5、序号底 789 对汉字底 793；font_scale 1.3 圆点中心 667 对「血」中心 665、序号/句点底 999 对「求」基线 999.4；两种字号下 3 行自动换行的段落圆点都只贴第一行；Enter 后自动变 `2.`） |
| 点正文任意空白 / 正文里任意一行，光标落在手指位置 | 通过（点「普通正文汉字对比ABCD」中段，输入 `K` 落在「对」与「比」之间；点最后一行下面的空白，光标夹到文末；左右留白同样进编辑） |
| 撤销 / 重做：连打几个字后逐次撤销回到原状，字数跟着回退 | 通过（60字 → 输入 ZZ/_Q/K 变 65字 → 连点「撤销」3 次回到 60字、重做变亮） |
| 格式工具条固定两排、按钮全部在 360dp 宽内（含 font_scale 1.3） | 通过（删掉缩进两颗后剩 12 颗，端上展开两排整屏可见、末位「清除」与「再点「文字」收起」都在屏内，无半截按钮） |
| 点正文任意空白处（含文字下方空白与左右留白）直接进编辑 | 通过（键盘弹起、工具条出现、光标按点到的那一行落位，不再一律跳文末） |
| 长按链接 → 中文动作层「跳转浏览器 / 复制链接」→ 点跳转才拉起浏览器 | 通过（Chrome 被拉起，返回后停在原页） |
| 选区工具条里没有英文项（6 项放不下时折叠成「⋮」图标，不再是英文 More） | 通过（`flutter_localizations` + `locale: zh_CN`；端上 uiautomator 读到的项为 跳转浏览器 / 复制链接 / 剪切 / 复制） |
| ⋯ 功能选项里的「导出这棵树 / 导入树文件」两行 | 通过（弹层四行全部在屏内，点击各自进到下一层） |
| 带图片导出：生成 `cache/exports/寻烬-树名-20261112-1014.json` 并弹系统分享面板 | 通过（分享面板列出 `寻烬-传输验证-20261112-1014.json`；文件内图片块为 `{"t":"i","d":"iVBOR…","m":"image/png"}`，绝对路径已去掉，段落与样式原样） |
| 只导文字：文件明显变小、正文一字节不动 | 通过（同一棵树 3332 B → 1425 B，`"d"` 不再出现，图片路径保留） |
| 从下载目录选 JSON 导入 → 新树出现并自动切过去 | 通过（标题变「传输验证（导入）」，文件夹 + 两条便签齐全，落库 id 全部为新生成） |
| 导入后打开带图便签，图片正常渲染（不再空白） | 通过（`files/note_images/import_1794478789984_1533.png` 已落盘，便签里显示原图；修复前该块 `p` 为空、图片位置空白） |
| 导入重名树自动加后缀 | 通过（原树仍在，新树为「传输验证（导入）」） |
| 主页第二张入口卡「税务与利润」→ 税务门户 | 通过（两卡并排、底栏与标题栏未变） |
| 首次进门户弹免责声明，点「我知道了」后再进不再弹 | 通过（`tax_disclaimer_ok_v1` 已落库） |
| 门户：旗舰卡 / 场景模板 2×2 / 三个分组列表 / 页脚政策版本 | 通过 |
| 综合税费：输入 200000 含税销售额，摘要条即时变 ¥188,005.94 | 通过（增值税 1,980.20、城建 69.31、教育 29.70、地方教育 19.80、小微所得税 9,895.34，与手算一致） |
| 点「明细」出弹层：大号数字 / 14 项明细 / 计算过程 / 政策提示 | 通过（弹层数字与摘要条一致，无溢出） |
| 明细里「存入历史」→ 提示「已存入历史」并关层 | 通过 |
| 历史页：记录卡（计算器名 / 今天 11:37 / 默认账本 / 结果）、账本 chips | 通过 |
| 历史页导出 CSV → 系统分享面板收到 `寻烬-税务计算-20261112-1138.csv` | 通过 |
| 星标收藏后门户顶部出现「常用」区 | 通过（点星标即出现在常用 chips） |
| 场景模板「自由职业者」→ 劳务报酬页预填 8000×12 → 预扣 15,360 | 通过（模板提示以 SnackBar 给出） |
| 门户「税种计算」里「工资个税（按月）」与「工资个税（全年）」两行并列，各自进页面 | 通过（按月排在全年上方，二者副标题区分「累计预扣」与「年终奖对比」） |
| 按月个税：工资 12000 + 三险一金 1500 → 摘要条 ¥165.00 | 通过（应纳税所得 5,500 → 3% = 165） |
| 按月个税明细层：13 项（含本月到手、本月个税占工资、累计适用税率）+ 5 步算式 + 4 条口径提示 | 通过（「展开全部 13 项明细」可展开，长文案换行无裁切） |
| 工资个税（全年）：工资 240000 + 奖金 60000 → 全年个税 24,870，并提示两法差额 6,210 | 通过（单独计税 19,080 + 5,790；合并 31,080；取较优） |
| 工资个税（全年）明细层：13 项明细 + 专项附加标准说明 | 通过（长文案换行正常，无裁切） |
| 主页第二张卡变「计算器」→ 计算器首页：财税 / 贷款 / 工资到手 / 大写 / 折扣 / 利息 / 单位 / 日期八个入口 | 通过（全部可点，无灰态「正在接入」；「规划中」段已删除；财税入口进原税务页，页内「常用」不混入折扣条目） |
| 贷款页默认 100 万 / 3.1% / 30 年 → 月供 ¥4,270.16、总利息 ¥537,259.04 | 通过（首期利息 2,583.33 与手算一致；明细表前 12 期列宽不溢出） |
| 贷款页开提前还款 10 万 / 第 12 期后：缩短期限省 ¥129,127.47 | 通过（端上输入金额后对比卡即时出数） |
| 同条件切「降低月供」：省 ¥51,716.77、新月供 ¥3,834.20、剩 348 期 | 通过（两策略结果不同，说明分支确实生效） |
| 大写页默认 1234.56 → 「壹仟贰佰叁拾肆元伍角陆分」 | 通过（小写回显 ¥1,234.56） |
| 大写页切「大写 → 数字」输 `abc` → 红字「这串大写认不出来」 | 通过（错误态与正常态切换正常，键盘不压排版） |
| 折扣页默认 99 元 / 85% → 实付 ¥84.15、省 ¥14.85、8.5 折 | 通过（四种优惠方式切换后均即时重算） |
| 比价页 29.9/500g 对 45.9/750g → 每克 ¥0.0598 对 ¥0.0612，B 贵 2.3% | 通过（结论写明「按 A 的单价买 750 克只需 ¥44.85，省 ¥1.05」，四位小数不糊成同数） |
| 工资到手页默认 20000 / 基数 20000 / 8·2·0.5·7%：到手 ¥16,155.00，个税 ¥345.00，个人扣款 ¥3,845.00（19.2%） | 通过（养老 1,600、医疗 400、失业 100、公积金 1,400 逐项对上） |
| 同上，把「本年度第几个月」改成 12：个税变 ¥1,150.00，到手 ¥15,350.00 | 通过（累计预扣跨到 10% 档，验证第 N 月口径真的在算累计） |
| 填年终奖 36000：单独计税 ¥1,080.00、并入多缴 ¥6,600.00、少缴 ¥5,520.00，结论「单独计税」 | 通过（对比卡按全年口径出数，与手算一致） |
| 月薪 30,000 预设一键填三个基数（30000），第 12 月到手 ¥20,800.00 | 通过（预设生效，单位成本随基数同步变） |
| 存款利息页默认 10 万 / 2.5% / 3 年单利：到期 ¥107,500.00，利息 ¥7,500.00 | 通过（切按年复利变 ¥107,689.06、按月 ¥107,780.01，四种计息方式都能切换并即时重算；「期限（年）」显示「3 年」不再是 ¥3.00） |
| 单位换算页默认 1 米 → 100 厘米，下方七类单位对照表齐全 | 通过（切「重量」后 1 毫克 = 0.001 克；温度 1 摄氏度 = 33.8 华氏度 / 274.15 开尔文；对照表为 1000 / 100 / 10 / 1 / 0.001，不带 ¥；「交换单位」后 1 厘米 = 0.01 米、千米一格 0.00001） |
| 日期计算页 2026-11-01 到 2026-11-03 → 2 天（含首尾开 3 天、其中工作日 2 天） | 通过（推算日期模式 2026-01-31 + 1 月 = 2026-02-28；端上推算模式已隐藏「结束日期」行；工作日 11-09 到 11-13 = 5 天，由 `calc_tools_page_test.dart` 与端上各验一次） |
| 主页第四张卡「倒计时与纪念日」→ 列表页 | 通过（四张卡在 1080×2400 上一屏放下，卡片区可独立滚动） |
| 列表页：5 分类 chip +「全部」、三种排序、底部口径说明 | 通过（空态文案与新建按钮同屏） |
| 新建页：名称 / 倒计时·正计时 / 目标日期 / 不限时间 / 农历回显 / 六种重复 / 5 类分类 / 含当天·按工作日 / 提醒三件套 / 备注计数 | 通过（选「每年农历」后出现口径说明；日期选择器里今天带圈） |
| 保存 → 详情页（大号天数、天周月年切换、精确时长、日期与计算、提醒摘要） | 通过（端上 Payday = 7 天、农历十月十二、提前 3 天 + 当天 09:00） |
| 未设时间的事件不再出现「还剩 6 天 22 小时」与「还剩 7 天」自相矛盾 | 通过（改报「还剩 N 天」+ 说明文案） |
| 倒计时填了过去的日期（2026-10-13，端上今天 11-13）：新建页出提示、点保存被拦、改成正计时后列表与详情都说「已过 31 天」 | 通过（提示条「这天已经过去 31 天了…」；弹窗三选「改日期 / 改成每年重复 / 改成正计时」；改后详情页大号 31 天、精确时长「已过 31 天」，重启 App 后仍在主列表，没被归档） |
| 首次进列表页弹系统通知授权 → 点 Allow 后 `POST_NOTIFICATIONS: granted=true` | 通过（`CountdownPage.initState` 里先 has 再 request） |
| 到点提醒真的落通知栏 | 通过（目标=端上今天 11-13、当天提醒 02:15，`dumpsys alarm` 可见 `COUNTDOWN_ALARM`；02:16 系统已投递 `NotificationRecord(pkg=com.example.studyapp channel=countdown_reminders importance=4)`，状态栏出现通知图标） |
| 提醒时刻已过时不静默：详情页写清「下一次提醒」 | 通过（Now by 当天 02:15 已过 → 「下一次提醒：没有可排的未来时刻」+「配置的提醒时刻都已经过去…」；每年重复 + 当天 00:00 的用例断言最近一次落在明年同期） |
| 提醒自检能读出真机状态 | 通过（模拟器上「系统检查」直接显示「『闹钟与提醒』未允许，会晚几分钟」，对应 `canScheduleExactAlarms=false`，`dumpsys alarm` 里该闹钟带 `window=+11s`） |
| 「15 秒后试一条」走完整链路 | 通过（点击后 `dumpsys alarm` 出现 `origWhen = 当前+15s` 的 `COUNTDOWN_ALARM`，到点 `dumpsys notification` 出现 `pkg=com.example.studyapp id=900000001 importance=4 channel=countdown_reminders`） |
| 时刻不把上午 12 点写成 0:00 | 通过（编辑页提醒时刻显示「凌晨 2:15」并附 12 小时制说明，详情页提醒行「当天 · 凌晨 2:15」；单测覆盖凌晨 0:00 / 中午 12:00 / 下午 5:00 / 深夜 11:59） |
| 精确闹钟不再因「闹钟与提醒」开关退化 | 通过（声明 `USE_EXACT_ALARM` 后 `dumpsys package` 显示 granted=true，系统检查从「未允许，会晚几分钟」变成「权限正常；已排 1 条」，`dumpsys alarm` 的 `COUNTDOWN_ALARM` 由 `window=+11s` 变成 `window=0 exactAllowReason=policy_permission`） |
| 后台限制可读出并给出入口 | 通过（「后台限制」行按 `PowerManager.isIgnoringBatteryOptimizations` 显示红字「未豁免电池优化，划掉任务后会被冻结」；「自启动」在模拟器上无对应组件时退到系统应用详情页，「电池不受限」走系统确认框） |
| 进程被杀后闹钟仍能拉起并发通知 | 通过（挂 15 秒探针 → 回桌面 → `am kill com.example.studyapp` → 到点进程重建（pidof 有值），`dumpsys notification` 出现 `id=900000001 importance=4`） |
| 桌面小组件：三个 provider 被启动器识别 | 通过（小组件选择器里「寻烬工具箱 3 widgets」，1×1 / 2×2 / 4×2 三张预览与描述都在；1×1 的尺寸标签已从 2×2 修正为 1×1） |
| 1×1 与 2×2 真的摆到桌面并渲染 | 通过（1×1 显示「倒计时 / Now by / 0」；2×2 显示两条：Now by 就是今天·2026-11-13、Payday 还剩 7 天·2026-11-20，页脚「共 2 条 · 点开管理」） |
| 点小组件回 App | 通过（点 1×1 直接落到主页四张入口卡） |
| 4×2 小组件实例化 | 未验证（4×2 预览贴在启动器底部胶囊下面，adb 合成手势点不到；它与前两者共用同一套 RemoteViews 渲染代码，只差行数） |
| 列表页首屏是标题栏 + 条目（无竖条、筛选收成一行） | 通过（1080×2400 截图：标题栏下方就是一行「全部 ▾ / 最近 ▾」，再往下第一张卡；卡片左侧 5px 竖条已去掉，改标题下第二行「● 生活 · 日期 · 周几 · 农历」；旧的三行 chip 折行消失，首屏多出约 100px 内容区） |
| 下拉胶囊可用：筛选 / 排序都在底部面板里选 | 通过（点「全部」弹出「按分类筛选」六项带色点与勾选，选「生日」后胶囊变成「● 生日」且列表只剩该类条目、空态写「这个分类下没有条目」；点「最近」弹出「排序方式」三项各带口径副标题，切「手动」后右侧出现「长按拖动排序」） |
| 手动排序是长按弹簧拖拽，松手落位且重启保留 | 通过（`input motionevent` 长按 900ms 后拖动：被拖卡片跟手、左右缩进 6、其余卡片弹簧让位，落位顺序变为 Payday / PASTDAY / Now by；`am force-stop` 重启后再切「手动」顺序不变。长按不动抬手仍弹编辑 / 移到归档 / 删除菜单） |
| 归档页与列表页同一套分类表达 | 通过（归档卡片第二行「● 生活 · 2026-10-13 · 不重复」，色点取该条目分类色；恢复后归档清空） |
| 深色主题下的新控件 | 通过（切深色后胶囊为深底浅描边、分类色点与分类名可读，无对比度问题） |
| 主页第五张入口卡「极简便签」→ 便签列表页 | 通过（五张卡在 1080×2400 一屏放下，第 5 卡中心 y=1550 命中，副标题「随手记 · 待办 · 日记 · 按日期归档」） |
| 便签首屏是标题栏 + 一行三胶囊 + 时间轴 | 通过（顶栏只有日历 / 回收站 / 导出三颗图标，三胶囊在 y≈318，底部三按钮「随手记 / 待办 / 日记」固定在 y≈2210，中间全部让给内容） |
| 随手记「启动即编辑」+ 无保存按钮 | 通过（进页键盘自动弹出、右上角自己变成「已自动保存」，副标题带秒级时间戳，返回后时间轴出现「随手记 · 06:42」；空文本退出不留记录） |
| 待办新建 + 截止时间 → 排上系统闹钟 | 通过（面板里选「明天 06:44」后截止行变琥珀色 chip；`dumpsys alarm` 出现 `tag=*walarm*:com.example.studyapp.MEMO_ALARM`、`window=0 exactAllowReason=policy_permission`） |
| 到点真的弹通知 | 通过（06:55 到点状态栏出现小图标，下拉通知栏主区「寻烬工具箱 · now / 待办提醒 / notify+now」，渠道 `memo_todo_reminders` importance=4 且有声音；勾选完成后对应闹钟同步撤销） |
| 类型筛选 + 待办清单视图 | 通过（面板四项「全部 / 随手记 / 待办 / 日记」带色点与勾选；切「待办」后整页变清单：未完成 2 条在上、可长按拖拽；已完成区块沉底并划线降色） |
| 勾选打完成时间戳、一键清空已完成 | 通过（勾选后出现「已完成 1 条 / 清空已完成」，确认弹窗写「清空后这些待办会直接消失，不进回收站」，点「清空」后记录数 5→4、已完成区块整块消失、两条未完成保留） |
| 长按拖拽换序 | 通过（`input motionevent` 长按 900ms 后拖动，卡片跟手、弹簧让位，松手顺序变为 Todo+alarm+test 在最上；重启后顺序保留） |
| 月 / 年汇总统计条 | 通过（选「本月」后胶囊变「2026年11月」，统计条显示「2026年11月 · 待办 3 完成 1（33%）· 随手记 1 条」） |
| 日历视图与按日筛选 | 通过（2026 年 11 月周一起头 6×7，13 号带圆点、今天浅底圈，底部「全部时间 / 看这个月」；点 13 号后胶囊变「11月13日」，列表只剩当天） |
| 详情页时间戳只读 | 通过（创建时间 2026-11-13 06:52:57、最后修改 07:01:13、完成时间（未完成）、截止时间 07:55 + 「清除」四行齐全，下方写「时间戳由系统自动记录，不能手动修改」） |
| 删除进回收站、30 天内可恢复 | 通过（确认弹窗「删除后会进回收站，30 天内可以恢复」→ 条目出现在回收站，显示「待办 · 剩余 30 天可恢复」+ 恢复 / 彻底删除，点恢复后回列表） |
| 导出 JSON / CSV 拉起系统分享面板 | 通过（`topResumedActivity=com.android.intentresolver/.ChooserActivityLauncher`，面板分别收到 `寻烬-便签备份-20261113-0716.json` 与 `寻烬-便签-20261113-0746.csv`，可分享到 Quick Share / Gmail / Drive） |
| 日记独立编辑页、同日可写多篇 | 通过（标题位写「标题（可以不写）」、正文自动保存、页脚「同一天可以写多篇，按日期归档」，返回后以「日记 · 07:16」落进时间轴） |
| 浅色主题下的便签页 | 通过（胶囊浅底描边、三类色点、截止时间胶囊、已完成降色都可读，无深色残留） |
| 强制停止后记录与待办闹钟都在 | 通过（`am force-stop` 后重启，记录条数与内容一致（5 条，密文落盘后解密正常），`dumpsys alarm` 里两条未完成待办的 `MEMO_ALARM` 仍在） |
| build26：统计页概览给同环比 | 通过（近 7 个月「较 2025 年 10 月 – 2026 年 4 月：支出 +312.7% · 收入 +135.9%」；口径拆分「较 2025 年 10 月 – 2026 年 4 月 +269.7%（¥552.96 → ¥2,044.12）」，上窗口金额与整段左移对得上） |
| build26：支出构成每类带增减 | 通过（其他 +156.9%、餐饮 +115.9%、娱乐 +4983%、通讯 +93.7%、医疗 新增、教育 新增；涨红跌绿，持平 / 新增 / — 三级文字色） |
| build26：Top 商户按规范名合并 | 通过（淘宝平台商户 ¥392.91(6)、莲洁超市 ¥301.45(59)（归一前被拆成两条）、中国电信 ¥231.95(12)、食堂收款 ¥216.50(44)、拼多多 ¥213.88(13)、A加游泳健身中心 ¥200.00(1)） |
| build26：固定支出卡与设置面板 | 通过（自动识别在本机数据下为空且给出条件说明（数据不满足阈值，非 bug）；手动勾「中国电信」后卡片「每月约 ¥33.13 · 1 项 / 中国电信 · 7 个月 · 每月 ¥33.13 / 每月 1 日提醒已开」；面板里有开关、提醒日 1/5/10/15/20、候选 Top 12 勾选框、「试一条通知」） |
| build26：原生提醒排期与投递 | 通过（`dumpsys alarm` 里 `LEDGER_ALARM` 恰 3 条（2026-12-01 / 2027-01-01 / 2027-02-01 09:00，其余同 tag 条目均为取消历史）；`POST_NOTIFICATIONS granted=true`；点「试一条通知」约 20 秒后通知栏出现「固定支出提醒 · 固定支出测试提醒」；`install -r` 重装后重排仍是 3 条、无重复） |
| build26：备份提示条与设置页副标 | 通过（记账页账本切换条下「还没导出过备份 · 账目只存在本机，建议导一份 JSON 备份 / 备份 / ×」，点 × 收起；设置页「备份到文件」副标「还没备份过」，备份成功后变「上次 N 天前」） |
| build26：分类预算在区间与年视图下按「月预算 × 月数」 | 通过（餐饮设 200 元/月后，7 个月区间块「分类预算（月预算 × 7 个月）餐饮 343.30 / 1,400」；年视图「×11 个月 餐饮 502.30 / 2,200」；年预算块「2,597.08 / 11,000 · 还剩 ¥8,402.92 · 月均 ¥236.09」） |
| build26：年视图同环比 | 通过（「较 2025 年：支出 新增 · 收入 新增」，去年无数据时按「新增」而不是 0% 或负数） |
| build27：设置面板出现「识别条件」行 | 通过（固定支出设置面板第一块是「识别条件 / 连续 3 月 · 波动 ≤10% · 每月 ≤2.5 笔 · 回看 8 个月（默认）/ 调整 ›」，其下仍是「每月提醒」开关、提醒日 1/5/10/15/20、候选 7 项（中国电信已勾、其余未勾）、「试一条通知 / 完成」） |
| build27：识别条件面板 | 通过（点「调整」弹出「固定支出的识别条件」，副标写明「放宽会多认几个，收紧只留最规整的。手动标记的商户不受这些条件限制。」；五个滑杆为 至少连续出现 3 个月 / 每月金额波动不超过 10% / 平均每月最多几笔 2.5 笔 / 往前看几个月 8 个月 / 最近一次距今最多 2 个月；底部「当前条件下自动认出 0 项」；「恢复默认」默认态禁用） |
| build27：放宽条件即时生效并落盘 | 通过（把波动拖到 115% 后结果框仍为 0 项（唯一接近的中国电信已手动标记、不走自动通道），关闭条件面板后外层摘要即时变「连续 3 月 · 波动 ≤115% · 每月 ≤2.5 笔 · 回看 8 个月」且「（默认）」消失；`am force-stop` 重启后重进仍是 115%；点「恢复默认」五条滑杆回默认、按钮变灰） |
| build28：明细里「改分类（顺手记住这家商户）」 | 通过（11 月 13 日「吉水县莲洁超市 3.60」明细弹层底部两行按钮：上为「改分类（顺手记住这家商户）」（bounds `[60,2010][1020,2154]`），下为「批量选择 / 删除」；点后弹出「这笔改到哪个分类」，餐饮 / 交通 / 购物 / 日用 / 娱乐 / 医疗 / 教育… 逐行整宽） |
| build28：改完即时生效并记住商户 | 通过（选「餐饮」后列表首行从「日用 -¥3.60」变「餐饮 -¥3.60」；设置页「分类规则记忆」副标变「已记住 1 家商户，导入账单时优先按它分」） |
| build28：规则面板与历史重分入口 | 通过（面板列出「莲洁超市 → 餐饮」，底部「重分 71 笔 / 清空记忆」；71 = 当前账本里莲洁超市仍记为日用、会被规则改掉的支出笔数；点规则行即删单条，删完变「还没记过规则。在流水里点开一笔，点「改分类」之后就会自动记住这家商户。」+「历史已一致」） |
| build28：规则落盘 | 通过（`am force-stop` 重启重进设置页，副标仍「已记住 1 家商户」，面板里规则仍在） |

<a id="sec-34"></a>
## 端上联调中修掉的真实缺陷

1. **命名弹窗红屏**：`showDialog` 返回后立刻 `controller.dispose()`，而弹窗此时仍在退场动画里、`TextField` 还在监听 controller，抛 `A TextEditingController was used after being disposed`，并连锁触发 `InheritedElement.debugDeactivated: '_dependents.isEmpty'` 断言（整屏红）。修法：把输入框交给 `_NameInputDialog` 这个 StatefulWidget 自持，在它自己的 `dispose` 里释放；同时删掉 `cognition_tree_page` 里那份重复的弹窗代码，统一走 `askNameDialog`。
2. **空目录引导弹窗按钮折成竖排**：`AlertDialog` 的 `OverflowBar` 在 232dp 宽弹窗里放不下三个中文按钮，自动竖排（原生版是横排一行）。修法：弹窗最小宽度 300、操作按钮改紧凑样式，并用 `Row` + `Spacer` 强制并排；同时补了一条断言「三个按钮纵向中心一致」的测试，测试视口改成真机尺寸才复现出这个问题。
3. **图标只转了 90°**：`Transform.rotate` 收的是弧度，早前按“0.5 圈”传值，`0.5 * π` 只有 90°；改为 0→1 的进度映射到 `math.pi * progress` 才是 180°。
4. **换肤上层缺底色**：两套场景叠放时上层一开始只画了卡片，圆内看到卡片换色、页底还是旧色、标题在深底上成深字；每个场景补 `ColoredBox(color: palette.surface)` 后正常。
5. **图标与扩散错开约 110ms**：靠 `Theme.of(context).brightness` 驱动图标时，`MaterialApp` 的 `AnimatedTheme` 要 200ms 插值，图标要到刷新率中点才翻。改为换肤自持状态 + 扩散与旋转共用一个控制器，实测 20ms 即起转、900ms 到 180°，与扩散同帧收尾。
6. **连点重复扩散**：扩散未完成时再点会又起一遍。加 `_revealing` 闸门 + `_reveal.isAnimating` 双重判定，期间点击直接丢弃。
7. **长按链接弹出一片空白**：flutter_quill 默认的链接动作弹层要读它自带的多语言表（`FlutterQuillLocalizations`），本工程没注册这套 delegate，`context.loc` 直接抛 `DiagnosticsProperty<void>`，弹层只剩空白同时每帧刷异常。修法：不注册 Quill 语言包，改用 `linkActionPickerDelegate` 换成自己的中文动作层（打开链接 / 复制链接），并把「打开链接」走本工程的 link channel——不能返回 `LinkMenuAction.launch`，那会走被我们故意留空的 `onLaunchUrl`，点了一点反应都没有。
8. **`flutter analyze` 被 vendored 插件的 test 目录污染**：`third_party/flutter_keyboard_visibility_temp_fork/test` 里的 mockito 示例没有依赖，报一串 `undefined_function`。修法：删掉 vendor 副本的 `test/`、`example/`、`analysis_options.yaml`，并在 `analyzer.exclude` 排除 `third_party/**`。
9. **删一张图把另一张也删了**：`deleteImage` 固定按「embed + 紧随的换行」删 2 个字符，而 `insertImage` 不补换行，连续插两张后 Delta 是 `[图1, 图2, '\n']`，删图1（count=2）连图2 一起吞。修法：先按 Delta 偏移算出图片左右各是什么字符（`_plainCharAt`），只有「左边是行首或换行、右边正好是换行」才算独占一行按 2 删，否则按 1 删；两图紧邻时只掉被点那一张。
10. **有序 `1.` / 无序 `·` 与正文对不齐**（本项目返工最多的一条，查了五层原因）：① 默认符号样式是 `leading`（行高 1.15），与正文 1.65 不一致；② `QuillBulletPoint` / `QuillNumberPoint` 是 `Container(alignment: topEnd, child: Text('•'))`，符号吃字体字形，中文字体里那个点又小又偏；③ quill 给符号区的高度约束取的是「整段」高度（`text_line.dart` 的 `maxHeight: _body.size.height`，一段自动换行成三行就给三行合计），所以任何按父高度居中的写法都会把符号居中到整段中间——真机上就表现为 `·` 或 `1.` 正好卡在两行之间；④ 用 `Text` 组件画序号，落笔比 `TextPainter` 量出的基线高约 6 设备像素（≈2dp）：`Text` 会继承主题 `DefaultTextStyle` 的 `leadingDistribution` / `textHeightBehavior`，与裸 `TextSpan` 的行内基线分配不同，系统字体放大后这个偏差还会随字号线性放大；⑤ 手算的 `SizedBox(height: fontSize*1.65)` 不跟 `TextScaler` 走，系统字体放大后盒子与字形脱节。
    修法（现行 `note_styles.dart` 的 `buildNoteListLeading(node, config, palette, {required textScaler})`）：`SizedBox(width)` → `Align(topEnd)`（先放松父约束，避免被拉满整段）→ 固定「一行高」盒子（高度用 `textScaler.scale(fontSize) * kBodyLineHeight` 算）→ `Stack(clipBehavior: Clip.none)` → `Positioned`；位置按实测基线摆——先用同一个 `TextPainter` 量一个汉字「国」拿到正文真基线 `bodyBaseline`，无序画 5dp 实心圆点、圆心 `bodyBaseline - scaledFontSize*0.36`，有序则量 `'1.'` 的基线、`top = bodyBaseline - 序号基线`，序号改用 `CustomPaint` + 同一个 `TextPainter` 直接 `paint`（测量与绘制同源，那 6px 偏差归零）；段落带 h1/h2/h3 或引用时字号改用该段真实字号（`_lineTextStyle` / `noteHeadingStyle` 单一样式源）。符号位 26dp、右端留 5dp，左留白由 `indentWidthBuilder` 返回 `26 + indent*16`。`customLeadingBlockBuilder` 在 11.6.0 标了 experimental，加了一行 `// ignore: experimental_member_use`。
    端上像素实测（1080×2400 / dpr 2.75）：font_scale=1.3 时圆点 ink 660–674（中心 667）对首字「血」ink 639–691（中心 665，差 2px），序号 `1` 与句点 ink 底 999 对汉字「求」ink 951–1006（真基线≈999.4，差 <1px，修复前是 993、正好高 6px）；font_scale=1.0 时圆点中心 604 对文字中心 602.5（差 1.5px），序号底 789 对「求」底 793（基线差 ~1.3px）。
11. **格式工具条右侧被裁**：14 个按钮排成一条 48 高的横向 ListView，总宽约 600dp > 360dp，只能横滑、贴边被截。修法：改成固定两排（样式排 + 段落排），按钮 42→38、文字按钮 46→42，两排各套 `FittedBox(scaleDown)`；后来又把「减少缩进 / 增加缩进」两颗删掉，两排剩下的 12 颗在 360dp + font_scale 1.3 的极端条件下也能整屏放下、右侧不再有半截按钮。
12. **点正文空白不进编辑**：正文区只响应光标点按，空白处（文字下方、左右留白）点了没反应。修法：便签内容外包一层 `GestureDetector(behavior: opaque)`，点空白调 `focusAtEnd()`（光标移文末 + 请求焦点），键盘与工具条随之上来。
13. **选区工具条的折叠按钮是英文 More**：`AdaptiveTextSelectionToolbar` 装不下的项折到一个溢出按钮，文案取 `MaterialLocalizations`，工程没挂中文 delegate 就是英文。修法：加 `flutter_localizations`，`MaterialApp` 设 `locale: zh_CN` 与三个 `Global*Localizations.delegate`，折叠位变成「⋮」图标、二级菜单全中文。
14. **编辑区域整体重做后自查出来的两个坑**：① `focusAt` 里把屏幕坐标直接喂给 `renderEditor.getPositionForOffset`，一开始怕坐标空间不对，端上逐个点位核对后确认——点正文中间某行，光标就落在手指正下方那个字后面；点最后一行下面的空白，夹到文末。② 工具条按钮坐标不能靠肉眼看缩略图估算（截图是被缩放到预览框里的），本轮验证时先按肉眼估的 y 去点「撤销」连点四次都没反应，改成按墨迹行/列聚类量出真实坐标（撤销中心 470×1412）才一次点中。这条写进验证纪律：端上点按前一律先量坐标。
15. **导入的图片全部丢成空块**：Dart 侧在 `.../transfer` 通道上调 `saveImage`，而 Kotlin 实现却写在了 `.../image` 通道，端上抛 `MissingPluginException(No implementation found for method saveImage on channel com.example.studyapp/transfer)`，被 `_restoreImages` 的容错 catch 吞掉后只把 `p` 置空——界面表现是「文字都在、图片位置一片空白」，很容易误判成图片解码问题。定位靠 `debugPrint` 把异常打到 logcat（`adb logcat -d | Select-String transfer`）。修法：把 `saveImage` 挪到 transfer 通道（与 `cacheDir`/`shareFile`/`pickFile` 同一处），重装后同一份文件导入，`import_<ts>_<size>.png` 落盘、便签里正常显示。教训：跨通道新增方法时，Dart 侧的 channel 名和 Kotlin 侧的 `MethodChannel` 必须成对改，容错分支不能把「通道没接上」当「单张图坏了」。另外 `NoteBlock.toJson` 早前在 `formats` 份数不足时会 RangeError（段落手写构造 / 老数据），已补成「长度不齐就按普通文字补齐」。
16. **企业所得税的纳税人类型编号在引擎与表单里对不上**：表单 `kCitTypeChoices` 是 0 小微 / 1 一般 / 2 高新，引擎却把 `type == 1` 当高新 15%，于是选「一般纳税人」时按 15% 算、选「高新」时按 25% 算，两个都错。定位方式是不猜结果、直接用测试把三档税率各自钉住（`tax_engine_test.dart` 的 CIT 三例），红掉后逐档对照才看出是编号语义反了。修法：引擎统一成 `type == 2 → 15%`、`type == 0 && 应纳税所得额 ≤ 300 万 → 5%`、其余 25%，并把两处「适用税率」明细行同步改掉。
17. **结果卡原来放在表单上方，输入时根本看不到**：初版把完整结果卡（大号数字 + 14 项明细 + 算式 + 三条提示）顶在页首，端上一屏只露出半张卡，用户往下滚到输入框时结果已经滚出屏幕，"实时重算" 的反馈等于没有。改成「顶部固定摘要条（结果标题 + 大号数字 + 复制 + 明细入口 + 单行警示）」+「点明细看完整结果卡弹层」，表单直接起在摘要条下面；`tax_calc_page_test.dart` 相应改成先断言摘要条上的数字、再点进明细断言保本营收。
18. **存款 / 单位 / 日期三页把纯数字当金额格式化**：`CalcLine` 的 `kind` 默认是 `money`，值走 `Fmt.money`，所以日期页明细显示成「不含首尾 ¥0.00 / 含首尾 ¥1.00」、单位页对照表全是「¥1,000.00 / ¥100.00 / ¥1.00 / ¥0.00」、存款页「期限（年）」成了「¥3.00」。这类行本是天数、倍数、单位数，不该带币种。修法统一走 `CalcLine.textOverride`（`CalcLine.text` 优先返回 override）：日期页给「2 天」这样的文本、单位页每行给 `_fmtNum(e.value)`、存款页写「3 年」并给「计息方式」保留文本行。断言补在 `calc_tools_page_test.dart`（对照表出现 `1000`、且不出现 `¥1,000.00`）。
19. **日期页「天数」输入框在相差模式里既没用又占位**：相差几天模式不需要「加减数量」，但初版无条件渲染，label 被折成两行、用户还会以为它的输入会影响结果。修法：只有推算 / 工作日模式才渲染「分隔线 + 天数行」，相差模式只留两个日期 + 含首尾开关；推算模式同时隐藏「结束日期」行（推算只需起始日期 + 数量），两处都用 `if (_mode != _DateMode.diff)` / `if (_mode != _DateMode.shift)` 条件展开，测试里断言切到推算后 `date_field_end` 找不到。
20. **单位页自己拼数值格式，出现「1.0000 米」「千米 0.00」**：`Fmt.number` 固定两位小数，对「1 米 = 1 米」这种整数和对 0.001 都不合适。新增 `_fmtNum`：≥10000 保留两位，其余按 6 位（小于 1 时 8 位）小数去掉尾零再去尾点，只有小于 0.000001 才走科学计数。中间版本对小于 0.0001 直接 `toStringAsExponential(4)`，端上「交换单位」后千米一格显示成 `1.0000e-5`，对照表里看不出量级，遂改成定点写法 `0.00001`，并在测试里钉住「出现 0.00001、不出现 1.0000e-5」。复验：1 米 → 对照表 1000 / 100 / 10 / 1 / 0.001；1 厘米 → 0.01 米；温度 1 摄氏度 → 33.8 华氏度 / 274.15 开尔文。
21. **类型筛选面板把已有筛选悄悄重置**：面板里「全部」与「下滑取消」共用同一个 `null` 返回值，`await showModalBottomSheet` 返回后代码把 `null` 当「用户选了全部」处理，于是随便关一下面板就把「待办」筛选重置成全量。修法：面板返回 `'all'` 哨兵表示真的选了全部，取消时 `picked == null` 直接 return。
22. **随手记 / 日记页的返回键回环**：编辑页用 `PopScope(canPop: false)` 拦返回，回调里又调 `Navigator.maybePop()`，`maybePop` 再次被 `PopScope` 拦下，形成「点了没退、要按第二次」的回环。修法：回调里改调 `Navigator.pop()`，一次退出；端上验证时「第一次返回只收键盘」是系统输入法的正常行为，不是这条缺陷的残留。
23. **加固定支出块时把 `_pieToggle` 的签名行 edit 吃掉了**：在 `ledger_stats_page.dart` 里插 `_fixedToggle` / `_fixedCard` / `_openFixedSheet` 时，`Edit` 的 `old_string` 收尾落在 `_pieToggle(AppPalette palette)` 这一行上，函数声明被替换掉，`flutter analyze` 报了 93 处「`_pieToggle` 之后所有实例成员 undefined」。教训：往长文件里插大段成员时，`old_string` 要收在一个完整的空行上，插完先 analyze 再动别的。
24. **商户归一把「某某科技有限公司」吃成空串**：早版规则是 `^(?:[\u4e00-\u9fa5]{2,})?(股份有限公司|有限责任公司|有限公司|分公司)$`，前导分组贪婪又可选，整串都能被它吞掉，于是规范名变成 `''`、分组里所有公司名并成一条空名商户。测试先抓到（`canonicalMap` 里出现空 key）。修法：前缀只做行政区剥、后缀只从尾部削，最多两轮，剥完若长度 <2 就退回原名。
25. **持平判定写反了两次**：`deltaText` 的单元测试一开始用 `deltaText(1, 1400)` 想验「持平」，实际是 −99.9%；换 `deltaText(1399, 1400)` 仍是 0.071%（大于 0.05% 阈值）。最后用 `3999 / 4000`（0.025%）才对上。教训：这类边界断言不要凭直觉挑数，先把阈值写进测试名。
26. **adb 截图尺寸与设备坐标不是 1:1**：`screencap` 出来的 1080×2400 图经 Read 展示后被缩到约 948×2000，按渲染图目测的坐标点「完成」全点空。换算系数 x≈1.139 / y≈1.2，或直接 `uiautomator dump` 取 bounds 更稳（Flutter 节点文本在 `content-desc`）。
27. **波动上限卡在 100% 导致话费永远认不出**：第一版 `deviationCeilPct = 100`，端上本机的中国电信逐月 2096–5988（波动 ≈112.6%），滑到顶也认不出来，而且这个上限本身是拍出来的。修法：上限放到 200%（注释写了理由：话费这类「基础套餐 + 偶尔叠加包」月份间会翻倍），`setFixedRules` 与 `_readFixedPrefs` 两处 clamp 同步从 (5,100) 改 (5,200)。教训：给用户调的上限要能覆盖真实数据的极端，不要卡在「看起来够用」的整数。
28. **插条件面板时又吃掉一个函数签名**：`Edit` 的 `old_string` 收尾落在 `Widget _fixedCard(AppPalette palette, List<FixedExpense> items) {` 这行，签名被替换掉，`flutter analyze` 一串实例成员 undefined，与第 23 条同型。教训照旧：`old_string` 收在完整空行上。
29. **`Slider(value: value.clamp(min, max))` 报类型错**：`num.clamp` 返回 `num`，`Slider` 要 `double`，改成 `.clamp(min, max).toDouble()`；顺带 `'${(t / 10).toStringAsFixed(1)}'` 触发 `unnecessary_string_interpolations`，去掉多余插值。

<a id="sec-35"></a>
## 1.1.0+2：试用版收口

本轮不换包名、不换签名，仍按自用试用处理；包名 `com.example.studyapp` 与 Flutter debug keystore 在上架前再统一替换。

- 搜索直达：结果行点击不再先弹只读详情，直接按 `entryId` 进入对应条目（便签详情、账本流水、专注记录、班次、称重/训练、打卡详情、倒计时详情、错题编辑、认知树文件/文件夹）。只有条目 id 缺失时才回落到模块首页。
- 记录页周/月复盘：在「今日」基础上增加「本周 / 本月」两档，复用 `SearchService.today` 的同一套字段与汇总口径，只把结束日期扩展为右开区间；周从周一开始，月按自然月。周/月时间线按日期分组，避免整月流水平铺失去时间锚点。
- 周/月区间内的打卡按「打过几天」汇总，并落到最后一次打卡日；错题到期数按区间结束时刻计算；历史区间不再用“此刻”的到期口径。
- 版本从 `1.0.0+1` 升到 `1.1.0+2`，README 同步本轮行为与限制。
- 仍保留的边界：搜索索引每次进页面重建，不落盘、不做增量；认知树不是 `ChangeNotifier`，树的改动不会让常驻记录页即时刷新，需要返回/重进或其它 store 触发刷新。

<a id="sec-36"></a>
## 1.1.1+3：记录页信息层级修正

本轮仍不换包名与签名，继续用 `com.example.studyapp` 和 Flutter debug keystore 做自用试用；只改记录页的显示层，不动汇总口径与数据存储。

- 概览统一为 2×2 四格：记录条数 / 专注时长 / 待办完成 / 结余，今日、本周、本月共用一套指标，不再出现「本月只有财务、今日只有待办」的维度跳跃。
- 「待办 2/2」拆成「待办完成 2 项 / 待处理 0 项」，避免把完成数和待处理数混成一个分数表达。
- 时间线条目按类型给独立图标：记账收入/支出/转账、日记、随手记、待办完成/到期、专注、工时、称重、训练、打卡、认知树笔记、错题录入/重做、倒计时分别使用不同图标，不再复用同一个方形笔图标。
- 收支与状态增加语义色：收入与已完成用绿色，待处理与倒计时用琥珀色，支出保持中性色；标题不再整行染绿，颜色只落在图标、金额和结余上。概览右下的收支副标压缩成「收 ¥x · 支 ¥x」单行，避免在半格宽度里折行。
- 时间线重排：时间列加宽、图标 30dp、标题 14sp、辅助文字 12sp 且从 `textTertiary` 提到 `textSecondary`；周/月按天拆成独立卡片，日期头带品牌色竖条和当天条数，减少整月流水挤在一张卡里的杂乱感。工时标题只保留「上班」或「上班 · 备注」，正常/加班区间移到辅助文字，避免长标题被右侧金额挤成两行；只有日期、没有具体时刻的打卡 / 称重 / 训练 / 无上下班时刻的工时在时间列显示「全天」，不再显示一排 `00:00`。
- 版本从 `1.1.0+2` 升到 `1.1.1+3`；`test/search_test.dart`、`review_test.dart`、`mistake_ui_test.dart`、`today_checkin_refresh_test.dart` 已按新的条目文案与概览键同步。

<a id="sec-37"></a>
## 1.1.2+4：时间线时间右移

本轮只调记录页时间线版式，不改数据和汇总口径。

- 时间从条目左侧的独立列移到条目右端并右对齐；有金额的条目，金额排在时间下方。左侧直接从图标和标题起读，不再为时间预留 38dp 空列，标题与辅助文字获得更多横向空间。
- 分隔线缩进从 58 调到 54，与图标后的文字起点对齐。
- 版本从 `1.1.1+3` 升到 `1.1.2+4`；代码改动仅 `lib/search/today_page.dart`，测试保持 496 项。

<a id="sec-38"></a>
## 1.1.3+5：记录页信息密度与语义色修正

本轮仍只改记录页显示层，不动数据与汇总口径。

- 头部去重：当前「今日 / 本周 / 本月」不再在标题下重复日期和「今天 / 本周 / 本月」；只有翻到历史日期时才补出「11 月 14 日 · 周六」或历史周/月区间。标题栏高度从 52 收到 46。
- 结余副标改成可换行的 `Wrap`：收入、支出各自是一个不可拆的文本块，半格宽度放不下时换行，不再用单行省略号截断。
- 当前区间记录不超过 2 条时，时间线下方出现「补一笔记录」卡片，提供「记支出 / 写便签 / 去打卡」三个直达入口；历史区间不显示，避免把新记录写错日期。
- 颜色语义拆开：绿色只表示收入与正结余；待办完成用蓝、打卡用紫、专注用青、体重训练用橙、错题用红、待办未完成与倒计时用琥珀，支出与转账保持中性。图标仍按类型区分，颜色不再一绿多用。
- 版本从 `1.1.2+4` 升到 `1.1.3+5`；`test/search_test.dart` 同步头部去重，新增补记入口与大金额副标断言，全量 498 项通过。

<a id="sec-39"></a>
## 1.1.4+6：记录页行高与结余副标收口

针对 47 条账目月视图暴露的两个问题，只改显示层。

- 时间线标题固定单行：加粗标题超过一行时用省略号收起，不再把行撑成两行；完整标题仍可点条目查看。行高因此一致，日期分组下不再高低不齐。
- 结余副标固定单行：收入、支出用 `FittedBox` 按可用宽度自动缩小字号，保持「收 ¥… · 支 ¥…」一行完整显示，不再换行，也不再撑高 2×2 概览的底边距。
- 时间线分区标题重排：一级「时间线」升到 15.5sp 并加主色竖条，二级日期标题退到 12.5sp + 浅色短竖条，两者左端对齐；一级标题右侧不再重复总条数（概览的「记录」格子已经给出），只保留日期分组右侧的当日条数；一级标题下方留白 16，二级标题与卡片之间留白 8。
- 版本从 `1.1.3+5` 升到 `1.1.4+6`；`test/search_test.dart` 新增大金额单行与长标题截断断言。

<a id="sec-40"></a>
## 1.1.4+6 二轮：记录页视觉收口

实拍 50 条 / 16 天月视图后，对「时间线」分区的四条批评（一级二级平级、竖线与卡片线断裂、两行间距不足、右侧条数重复）以及整页「糊成一块」的观感统一处理，仍只改显示层。

- 字号归并成四档：页面标题 22、概览数值与分区标题 16、条目主行 13.5、辅助行 11.5。原来 11.5/12/12.5/13/14/15.5/16.5 七档相邻只差 0.5，等于没有层级；现在相邻至少差 2.5。
- 两根竖条全部删掉：一级「时间线」改纯文字 16sp/w700，二级日期标签改 11.5sp/w600 的次要色，两者与卡片左缘同在 16。原先一级竖条占位把文字推到 15、日期竖条把文字推到 31、卡片边在 16，三条线互不对齐。
- 当日条数降到 11.5sp 三级色并右侧留 14，与卡内金额列右边缘对齐，不再比金额更靠外。
- 时间并入辅助行首：`15:16 · 支出`、`全天 · 打卡 · 12 天 · 连续 6 天`；右列只留金额一个数字轴（13.5sp/w700），删掉原来的时间列。右侧不再出现「概览条数 / 日期条数 / 行内时间 + 金额」三层数字列。
- 卡片改用 `surfaceContainer`、去掉描边：深色下页面 15 / 卡片 26，区块间有真实色差；此前卡片与页面同为 15，只能靠描边区分，几十条糊成一片。
- 图标底统一中性灰（`textSecondary` α 深 0.10 / 浅 0.06），类型色只留在图标本身，彩色小方块不再和金额抢注意力。
- 概览数值新增 `valueColor`：记录、专注、待办用主文字色，数值为 0 时降到次要色，只有结余保留绿 / 中性语义色，四格里「记录」重新排到第一眼。
- 间距：概览到分区 24、分区到首个日期 14（日视图 10）、日期到卡片 4、组间 24，装饰层减少后用留白承担分组。
- 补记卡按钮底从 `surfaceContainer` 换成 `surface`：卡片本身改成 `surfaceContainer` 后，两者同色会让三个入口退化成裸文字。
- 验证：`dart format` 0 变更、`flutter analyze` 干净、`test/search_test.dart` 18 项、全量 498 项通过；APK 76,062,703 B。

<a id="sec-41"></a>
## 1.1.4+6 三轮：记录页后续四项（未升版号）

中度版验收后按 backlog 只做四项，仍不改版号（`1.1.4+6` 与上一版同名不同内容，靠 SHA 区分）。

- 错题按状态分色：`_visualOf` 里错题从恒定红改成 `entry.good ? 次要色 : 红`——重做「会了」的题退回中性，红色只留给「还错」和新录入的题。不用绿色，因为本页绿色已是收入 / 正结余的语义。
- 概览第一格 label 从「记录」改成「条目」：与页面标题「记录」同屏重复的问题只在这一处收口，页面标题不动，已验收的版式不变。
- 类型筛选：新增 `_typeFilter` 状态（切区间 Tab、选日期都重置为 null），`build` 里按当前区间条目统计 `typeCounts`，筛选条只在出现两类以上时渲染，落在「时间线」标题与首个日期组之间。选中才上 `brandBlueDark` 药丸底（深 0.26 / 浅 0.16），未选中是纯文字、不放大内边距，文字与标题、卡片左缘对齐。短标签：账目 / 工时 / 打卡 / 便签 / 专注 / 体重 / 倒计时 / 错题 / 认知树（`memo` 模块同时装待办与手记，统一叫「便签」）。
- 筛选只改列表，不改概览：区间总量、收支、结余、待办仍是整段口径，避免筛到某一类时数字失真；日期组右侧的「N 条」随筛选重算。
- 全天记录排序显式化：`compareTimelineEntries` 从 `search_service.dart` 的内联 lambda 提到 `search_models.dart` 顶层，规则为 allDay 优先再比时刻，不再依赖「全天的时间恰好是 0 点」这一巧合。
- 验证：`dart format` 0 变更、`flutter analyze` 干净、`test/search_test.dart` 21 项（新增筛选、条目 label、全天排序三项）、全量 501 项通过；APK 76,062,703 B。端上复验深 / 浅本月与筛选态，今日页只有一类记录时筛选条不出现。

<a id="sec-42"></a>
## 1.1.4+6 五轮：类型筛选收成图标、待处理口径修正、日期组排序修复

- 筛选从标题下方那排文字药丸改成图标，位置移到「时间线」标题行右侧：账单 / 专注 / 待办 / 记录 / 全部，从左到右（账单最常用放最左，「全部」压最右当复位键）。图标 28×28、圆角 8、间距 8；选中才给底（`brandBlueDark` 深 0.26 / 浅 0.16），未选中只留 `textTertiary` 图标，名称与条数走 Tooltip。有记录才出现，空区间不显示。
- 四个分类档语义收干净：账单＝记账；专注＝专注；待办＝便签里的待办条目；「记录」只收文字类（日记、随手记、认知树、错题）。工时、打卡、体重、倒计时、计算器历史都是单条汇总型、没有按类翻看的需求，只在「全部」里出现——以前它们被塞进「记录」，点进去看到「上班 ¥172.00」会误读成账目。选中哪一档就停在哪一档：区间里一条都没有也允许停留，列表给出空态「今天 / 这一天 / 这一周 / 这个月没有<档位>记录」（「记录」档写「没有文字记录」）；再点一次已选中的档位等于取消，回到「全部」。区间内 0 条的档位在图标上提前降权（`textTertiary` α 0.45），Tooltip 写「<档位> · 本区间没有」或「<档位> · n 条」。「全部」的条数取整段区间条目总数，不再被当成 0 条降权。
- 修一个排序 Bug：周 / 月视图的日期组会乱序（例：11/15 → 11/17 → 11/16）。根因是 `compareTimelineEntries` 让 `allDay` 全局优先，把 17 日的全天待办抬到 16 日之前，而分组按相邻同日聚组，组序跟着错。现在先比日期（年月日构造 `DateTime`），同日再 `allDay` 优先，最后比时刻。
- 修一个口径 Bug：概览「待处理」以前只统计「填了截止日期且已到期」的未完成待办，没填截止日期的待办恒被漏成 0 项。现在未勾选即计入；没有截止日期的待办只在它被记下的那天进时间线（meta「待办 · 待处理」、按全天排），不会天天冒头。
- 验证：`dart format` 0 变更、`flutter analyze` 干净、`test/search_test.dart` 24 项（含空档位停留 / 再点取消、跨日期排序、「记录」档只收文字类）、全量 504 项通过；APK 76,062,703 B、SHA-256 `A2886A17…`。端上复验深 / 浅色本月：五图标新顺序（账单 566 / 专注 665 / 待办 773 / 记录 881 / 全部 990，y≈957），0 条的「专注」「记录」图标降权；点「记录」停在这个月没有文字记录，点「账单」只剩 16、17 日四笔账目；回「全部」后日期组为 15 → 16 → 17，17 日组内全天待办排在 01:22 的账目之前，概览「待处理 1 项」与时间线「hkkjljk 全天 · 待办 · 待处理」互相印证。

<a id="sec-43"></a>
## 1.1.4+6 七轮：概览卡精修

- 用户实拍反馈「概览不够精致」。改动集中在概览卡（`_SummaryCard` / `_SummaryMetric`），不改信息口径：
  - 去掉 2×2 之间那三根分隔线（一条水平 + 两条 48 高的竖线）。真机上 46 条 / 16 天这类长文案一挤就切成表格，改用 24 横向、16 纵向留白分组，`_MetricDivider` 一并删除。
  - 四个图标 glyph 由各自的语义色（黄 / 粉 / 橙 / 绿）统一改成中性 `textSecondary`，识别交给形状与标签。四色并排是"土"的主要来源，颜色只保留给结余数值（正绿 / 负红）与收入副标。
  - 数值字号 16→18、字距 -0.4、`tabularFigures`；为 0 的指标（0 分钟 / 0 项）降一档到 `textTertiary`，让有数的那格自然突出，四格不再等权重。
  - 图标盒 28→30、圆角 9→10；卡片 padding 14/12→16/15、圆角 16→18；深色下补 1px `cardStroke` α0.6 描边，浅色不加（浅底靠 `surfaceContainer` 对比就够，加线反而脏）。
  - 「待处理 n 项」曾试过暖色提醒，实拍显得跳、破坏灰阶层级，已回退为次要色。
- 验证：`flutter analyze` 干净、全量 504 项通过；APK 76,062,703 B、SHA-256 `DC242DFF…`。端上复验黑白 / 紫色色板的深色本月与浅色本月，概览卡边界清晰、四格留白均等，时间线与筛选不受影响。

<a id="sec-44"></a>
## 1.1.4+6 八轮：概览四格改成内嵌微卡，并接通跳转

- 用户反馈：去掉网格线后四格只剩留白分组，真机上「难以把视线聚在单个模块上」。不改回线条——把 2×2 拆成四块内嵌微卡：每格自带底色（深色在卡片底上叠 5% 白、浅色用纯白）与 13 圆角，格间 10 留白，外卡 padding 收到 10。分组靠底色差 + 缝隙，而不是描边；浅色下补一层 4% 黑的极淡投影让小块浮起来。
- 四格各自成门：
  - 「条目」不跳页，只把类型筛选复位回「全部」——它本来就指整段时间线。
  - 「专注」→ `FocusRouter.open`；「待办完成」→ `MemoRouter.open`（便签页）；「结余」→ `LedgerRouter.open`（有锁时先走去解锁页）。都复用既有 router，不绕过锁与加载逻辑。
  - 从目标页返回时保留当前区间与筛选，不重置；各 store 本来就是 ChangeNotifier，返回后数据自动刷新。
  - 每格用 `Material` 承载底色与圆角再套 `InkWell`：水波被圆角裁住，测试环境也不会再报 `No Material widget found`。
- 验证：`flutter analyze` 干净；`test/search_test.dart` 25 项（新增「概览四格可点：点『条目』把筛选复位回全部」，并断言另外三格都挂着 InkWell）、全量 505 项通过；APK 76,079,087 B、SHA-256 `F4E9C61D…`。端上本月光/暗两套：点结余进记账页（2026 年 11 月）、点专注进学习专注、点待办进便签（见 hkkjljk）、先筛「账单」再点「条目」回到「全部」15→16→17 全部恢复。

<a id="sec-45"></a>
## 1.1.4+12 十四轮：双面卡两面等高，正面照参考图重排

- 用户实拍反馈三条：卡片翻转后高度变高了，不喜欢；卡整体不够精致；正面照参考图、把「点一下翻到今年」删掉，背面把「按本机记录统计，不含未来日期」删掉。
- 等高是真毛病：上一轮两面各按内容定高（正面约 110、背面约 128），外面套 `AnimatedSize` 补间，结果是「翻一下，下面整页往下挪」。补间只是把跳变摊平，高度差本身还在。现在 `_FlipCard` 里用 `SizedBox(height: _faceHeight)` 定死 108，两面都塞进这个高度，`AnimatedSize` 整个删掉——等高之后它没有存在理由，翻转只发生在 3D 旋转里，卡不长不缩，下面的内容一个像素不动。测试里对着 `ValueKey('mine_card')` 量翻面前后高度，两次都断言相等。
- 正面照参考图改成名片式：左边字标 50×50（圆角 16、字号 20），右边三行紧凑地堆在一起——名称 19 w700 + 「自用试用版」徽章、副标题 11.5、版本行 11.5。整组在卡内垂直居中（`MainAxisAlignment.center`），不再用 `spaceBetween` 把底行拽到卡底，中间那段空档自然消失。「点一下翻到今年」连同那个 `Icons.refresh` 一起去掉，翻面提示改由背面右上角的「年度回顾」胶囊承担。
- 版本行换成参考图的写法：`应用版本：1.1.4（Build 12）`。为此把 `app_info.dart` 拆成三个常量：`kVersionNumber`（点号前半段）、`kBuildLabel`（加号后半段）、`kVersionLine`（名片正面整句），`kVersionLabel`（`1.1.4 · Build 12`）给关于页版本胶囊用。
- 背面删掉统计口径那句，剩两段：年份 + 入口贴顶、三列数字贴底。只有「还在读」和「今年没记录」两种情况才补一行提示（`_GlanceNote`），有数据时不渲染——那行字被点名删了，别再塞回来，测试里加了 `findsNothing` 守着。
- 精致度这几处还在：`_HeroCard` 圆角 20 + `outlineVariant` 75% 的 1px 细边 + `shadow` 6% 的 14px 落影（阴影在 Transform 里跟着卡一起转）；「年度回顾」是淡胶囊（`primary` 10% 底、圆角 9、紫字 + 紫箭头）；字号层级统一为名称 19 / 年份 13 / 数字 20 / 单位与标签 10.5 / 空态提示 10。
- 踩坑两条：`_FlipCard` 是私有 StatefulWidget，加 `ValueKey` 要给构造函数补 `super.key`；104 高度在空态（三行都渲染时）会溢出 1 像素，`flutter test` 直接报 `RenderFlex overflowed`，抬到 108 才干净——这个值是被空态卡住的，不是拍脑袋。
- 验证：`flutter analyze` 干净、`test/mine_page_test.dart` 8 项、全量 509 项通过；端上浅色、深色两面各拍一遍，卡框两次都在同一 y 位置，翻面不动下面任何一行。
<a id="sec-46"></a>
## 1.1.4+13 十七轮：首页便签三格与打卡/今日双卡

首页原来要靠「最近记录」反查模块，记录一多就找不到入口。这一轮把每日高频动作提到首屏，六层结构自上而下：置顶栏 → 工具入口行 → 便签三格 → 打卡/今日双卡 → 最近记录 → 底部 Tab。除三四层外全部保持原样。

- **便签三格**（`HomeMemoEntries`）：随手记 / 待办 / 日记三等宽、间距 8、高 52，点一下直接进编辑——随手记走 `MemoRouter.openQuick`、日记走 `openDiary`、待办直接弹「新建待办」面板。三格刻意等宽：宽度差会被读成「某一项更重要」。
- **左卡（打卡 / 待办双页，`HomeSwipeCard`）**：`PageView` 两页，卡头标题随页面在「打卡」「待办」间切换，底部两个 5dp 页码点（当前页用 `brandBlueDark`）。打卡页默认可见 3 条、可下滑看更多；点左边圆圈即写当天打卡（`CheckInStore.toggleDay`）。横向左滑切到待办页，只列未完成的，点一下即 `MemoStore.toggleDone`，勾掉的立刻移出、后面的补位。空态分别是「还没有打卡项」「待办都清空了」。

  过渡按「离中心多远」做了两层处理（`_fadePage`）：透明度 `1 - t`、缩放 `1 - 0.06t`，每页另加 6dp 水平留白。原因是两页共用同一个卡片窗口、每页宽度等于卡片内宽，默认 PageView 滑动时上一页整体左移、文字撞到卡片左边缘会被裁成半个字，同时下一页从右侧压进来，观感像两套内容在同一个卡里打架。淡出之后离开的页先退场，交界处不再平权；留白让撞到边缘的是空白而不是笔画。`test/home_swipe_card_test.dart` 锁住这条：滑动中至少一页 opacity < 0.7，松手落定后两页都回到 1。
- **右卡「今日」**（`HomeTodayCard`）：专注分钟 / 完成件数 / 记录条数，口径与记录页一致（都取 `SearchService.today()`）；底部一行日记状态，没写显示「今天还没写日记」并可点进日记，已写则显示「今天已写 N 篇」。
- 两张卡严格 1:1：`Row` + 两个 `Expanded` 各包 `AspectRatio(1)`，中间间距 12。外壳统一圆角 16、内边距 `(12, 8, 12, 6)`。

### 测试

新增 `test/home_panels_test.dart` 5 项：三格与双卡 key 齐全、1:1 等宽等高且左右对齐、打卡空态 + 右卡 0 值 + 日记提示、打卡行点击即勾选当天、左卡横滑一页进待办并勾选后移出。`flutter analyze` 无问题，全量 `flutter test` 518 项通过。

顺手修掉两个连带问题：右卡内容在 800×600 测试视口下 `Column` 溢出 12 px（三行各包 `Expanded`、去掉 `_TodayRow` 里写死的 35 高）；右卡新增的「记录」标签与底栏 Tab「记录」同名，`find.text('记录')` 命中 2 个，改为在 `AppTabBar` 内查找。

### 端上验收（emulator-5554，深色）

- 首屏六层全部落位。
- 左卡横滑 → 标题变「待办」、页码点移到第二个、列出未完成项；右滑可回打卡页。
- 点日记格 → 直达日记编辑页（日期 2026-11-18、「已自动保存」）。
- 点待办格 → 弹「新建待办」面板；输入保存后左卡立刻多一行，右卡「记录」0 变 1。
- 点待办行 → 勾掉后移出、下一条补位；右卡「完成」1 件、「记录」1 条，最近记录里该条变「待办 · 已完成」。
- 点打卡圆圈 → 变实心打勾、右侧「未开始」变「1 天」，最近记录新增「打卡 · 当天 · 连续 1 天」（验收后已点回未打卡，不留测试数据）。

### 换肤跳页与「今日」卡头（同一轮内修掉）

- **左卡换肤时先跳回打卡、再跳回来**：根因是换肤用两套完整场景叠放，页码只活在某一套的 State 里，扩散时露出的那一套还是初始的第 0 页。改法与首页滚动偏移同一套路：`MainPage` 持有一个 `ValueNotifier<int> _swipePage`，两份 `HomePage` 共用，`HomeSwipeCard` 用 `PageController(initialPage: 共享值)` 起步、翻页回写共享值、被另一套改动时 `jumpToPage` 跟上。扩散层首帧就落在正确的页，提交后重建的新场景也不回弹。新增测试：两套场景并排，滑其中一套，另一套跟着换页，重建后仍停在待办页。
- **点右卡「今日」进的是裸页**：原来 push 的是 `TodayPage`，它是给「记录」Tab 用的内容页，自己不带 Scaffold 与安全区，于是标题顶进状态栏、底色透出外层（截图里能直接看到「记录」上半截被切）。现在与「最近记录 → 全部」走同一个回调，直接切到「记录」Tab（默认档就是今日），页面结构和配色都跟随主壳；只有在没有主壳回调时（独立使用 / 测试）才自己 push，并补上 Scaffold 与 SafeArea。
### 已知限制

- 左卡的横向翻页没有可见箭头，只有一个页码点，第一次用不一定意识到能滑。
- 1:1 在 393dp 宽屏上每卡约 182dp，行内文字可用宽度只剩约 122dp，打卡名与待办内容超过 7–8 个汉字会被单行省略截断。
- 打卡与待办都是「点一下就切换」，没有长按菜单，误触只能再点一次撤回。
- 「待办」那一格点开是新建，不是进清单；要看全部待办仍走工具行的「便签」入口。

<a id="sec-47"></a>
## 1.1.4+13 二十九轮：记录页点一条消息，直达那一条

用户实拍：记录页点时间线里的消息会弹底部抽屉，抽屉本身要留着，但底下那颗按钮原来只进模块首页——记录一多，进去还得自己翻。这一轮抽屉一个像素没动，只改按钮去哪。

- **按钮文案按类型写清**：`showHitSheet` 新增 `onOpen` / `openLabel`，文案不再一律「打开XX」——日记「打开日记」、打卡「打开打卡」、认知树笔记「打开笔记」、专注「打开学习专注」、体重与训练「打开体重与训练」、倒计时「打开倒计时」、错题「打开错题本」；随手记 / 待办 / 账单统一「打开这一条」（`entryId` 有值就是这一条，没有才退回「打开XX」）。
- **分派入口 `lib/search/timeline_router.dart`**：`openTimelineEntry` 按 module 分派。时间线原来构造 `SearchDoc` 时不带 id，所以永远落 `openModule` 的空 id 分支；现在 `TodayEntry` 补了 `entryId / parentId / entryKind`，`today()` 每个构建点都把真实 id 写进去（记账 `e.id`、打卡 `habit.id`、便签 `item.id`、认知树 `node.id + tree.id`、体重 `w.id`、训练 `t.id`、错题 `log.itemId`）。
- **随手记 / 待办 / 账单：进模块并滚到屏幕中间 + 亮 1.5 秒**。`MemoPage(focusId:)` 与 `LedgerPage(focusEntryId:)` 各带一个 `_focusOn`：逐帧取目标 `GlobalKey` 的 context，命中就 `Scrollable.ensureVisible(alignment: 0.5, 320ms, easeOutCubic)`，再 `setState` 上高亮、等 1500ms 撤掉；没命中就按 0.75 屏 `jumpTo` 往下推，最多 16 帧（异步加载完列表的场合）。记账页原来 `initialEntryId` 是搜索直达语义（`_bootstrap` 里弹详情），这里另设 `focusEntryId`，锁页 `LedgerLockPage` 透传，解锁后仍定位。
- **高亮必须叠在卡片上面**。`MemoCard` 是 `Material(color: palette.surface)` 的不透明白底 + 1px 描边，第一版把色垫在卡片下面，端上完全看不见（照 ts9 留证）。改成 `Stack(fit: StackFit.passthrough)` + `Positioned.fill(IgnorePointer(DecoratedBox))` 压在上层：淡底 + 品牌色 55% 描边，圆角同 16，只铺色不改尺寸，亮灭两态不顶列表高度。账单行本身是透明的 `InkWell`，色可以直接落在行壳上（`Container(key: _focusKey, decoration: …)`）。
- **日记 / 打卡 / 认知树文件要「两层栈」**：直接从记录页 push 详情，返回会落回记录页而不是模块首页。`_pushStacked` 先压模块首页再压详情，于是返回一次到模块首页、再返回回 App 主界面（记录 Tab）。日记走新增的 `MemoRouter.openDiaryFromList`（先 `MemoPage()` 再 `MemoDetailPage(id:)`，第一个 push 不 await）；认知树仍是「首页 → 文件夹 → 文件」按 `parentId` 逐层。
- **专注只跳首页不带内容**（不传 id）；体重 / 训练同样只进首页。
- **工时条目从时间线彻底剔除**：`today()` 里那块 `entries.add(...)` 整块删掉，只保留 `workMinutes / workPay` 累加给概览四格用，时间线不再出现「工时」行（筛选行的「专注」档仍在，专注记录照旧显示）。
- 踩坑三条：`dart:async` 的 `unawaited` 要显式 import；`GlobalKey.currentContext` 取到的 context 需要 `target.mounted` 守卫，否则 `use_build_context_synchronously` 报错；`_pushStacked` 的 detail 是 `WidgetBuilder`，得写 `(_) =>`。
- 验证：`flutter analyze` 干净；新增 `test/timeline_route_test.dart` 2 项（便签页把目标滚到屏幕中间、抽屉按钮按类型写清且点完收起），全量 549 项通过；APK 73.4MB。端上逐条走完：账单「打开这一条」→ 记账页该行灰底高亮、1.5 秒后恢复；随手记 → 便签页 memoone 高亮再熄灭；日记 → 日记详情，返回落便签首页；打卡「打开打卡」→ 打卡详情（连续 2 天 / 里程碑 / 11 月日历），返回落打卡首页；认知树笔记 → 文件编辑页，返回一次到认知树首页、再一次回 App 记录页；专注「打开学习专注」→ 专注首页 25:00 未开始、科目留在「编程」，不带那一条记录。
- 已知限制：模块里只有一两条时列表撑不满一屏，`ensureVisible` 没得滚，目标就停在原位（不是没生效）；账单同理，一笔账目只能靠高亮认。

<a id="sec-48"></a>
## 1.1.4+13 十八轮：便签删除改成左滑 / 多选 / 回收站兜底

实机反馈的原话：「便签里面的删除功能也太那啥了吧。如果说我要删除多的记录，还要一个一个点去删」。根因是列表页根本没有删除入口——`MemoCard` 只接了 `onTap` 与 `onToggle`，删除按钮只长在详情页顶栏，于是删一条的动线是「点进详情 → 点垃圾桶 → 确认 → 返回」，删 N 条要进出 N 次。底层其实齐备（`moveToTrash` 进回收站、`deletedAt` 记时间、加载时清超期、回收站页可恢复），缺的只是列表层的手势与批量入口。

按 iOS 的分工补三层，不做二次确认——误删由「保留 30 天可恢复」兜底：

- **单条交给手势**：列表行外包一层 `Dismissible`（`MemoSwipeRow`，只允许从右往左、阈值 32%、`resizeDuration: null` 让移出后立刻从树里消失）。滑过阈值整张卡片跟着手指走，露出圆角 16、`danger` 底的垃圾桶，删完浮出「已删除「xxx」 · 撤销」。纵向滚动与长按拖动照旧归 `ListView` / `SpringReorderList`，横向只归 `Dismissible`，两边不抢手势。
- **先摘再放**：删掉的那一条立刻从列表里摘掉（`_pendingDelete` 集合），等 `moveToTrash` 落盘完成再放开。不加这一手的话，`Dismissible` 已经移出而数据还没变，列表重建会把它闪回来。
- **批量交给模式**：顶栏右侧「选择」进多选态（`_selecting` + `Set<String> _selected`）。进去后标题变「已选 N 条」、副标提示 30 天可找回、右侧换成「全选 / 完成」、三个筛选胶囊降到 45% 并禁用、每行左侧出空心圆、点行即勾选、待办的完成圈隐藏（免得一行两个圆）。底部换成操作条：待办视图是「标为完成 + 删除 N 条」，其余视图只有「删除 N 条」；退出走顶栏「完成」或系统返回（`PopScope` 拦住，只有非选择态才允许 pop）。全选只作用于当前视图——待办视图是全部待办，时间轴视图是当前筛选结果。
- **安全交给回收站**：回收站页从 `StatelessWidget` 改成有状态，加了同一套选择态，底部「恢复 N 条 / 彻底删除 N 条」。恢复不留痕迹、不确认；彻底删除不可逆，批量这一下弹一次「彻底删除 N 条？」。
- **存储层一次写盘一次通知**：新增 `moveManyToTrash`（跳过已删的，不刷新旧删除时间）、`setDoneMany`（只碰待办）、`restoreMany`、`purgeMany`。批量删 20 条不再写 20 次盘。

顺手两处收口：撤销条改 `SnackBarBehavior.floating` + 底部留 84，原来 fixed 的会把底部那排新建按钮压掉一半；删除按钮的填充色在深色主题下偏亮（`danger` 是 `#FF6B70`），统一向黑 lerp 22%，白字才立得住。

### 测试

`test/memo_test.dart` 加 9 项：左滑一条进回收站并出撤销条、多选勾两条一次删掉且不碰没勾的、选择态按返回只退出选择、回收站选择后批量恢复；存储侧覆盖批量进站去重与跳过已删、不刷新旧删除时间、批量恢复只动传进来的、批量彻底删除只在回收站范围内生效、批量勾选不碰非待办。`flutter analyze` 无问题，全量 `flutter test` 528 项通过（原 519 + 9）。

### 端上验收（emulator-5554，深色）

- 列表页左滑「verify」→ 该条消失、顶栏 5 条降 4 条、底部浮出「已删除「verify」」，点「撤销」后记录回来且排到最新。
- 点「选择」→ 标题「已选 0 条」、筛选胶囊变暗、每行出空心圆；勾两条后变「已选 2 条」、两行淡色底。
- 底部批量条「删除 2 条」在一处占满整行（待办视图才多一个「标为完成」），撤销条浮在它上方，不再压住按钮。

<a id="sec-49"></a>
## 1.1.4+13 二十七轮：专注页三个结构改造（计划胶囊 / 刻度游标 / 设置整页）

用户拿了手账风专注 App 的专注页与设置页做参照，裁定其中三个「结构」值得借：轮次信息提到明面、表盘里加刻度轴、设置从抽屉升整页。只借结构，不借那套米白网格纸 + 线描插画 + 黄色开关的视觉语言 —— 这套语言本项目和现有的黑灰体系没有共同点，搬过来只会在一个页面里混血。功能项（连续专注次数、沉浸模式、悬浮窗、屏幕常亮）本轮未做。

### 一、顶部「当前计划」胶囊

原先把「这一轮多长」的四颗时长芯片横在表盘下面，而轮次默认值又藏在设置抽屉里，两处说的是同一件事。改成盘上方一颗胶囊：`25 分钟一轮 · 休 5 分钟`（末尾 `expand_more_rounded`），点它弹「这一轮多长」面板（`showAppSheet` + 四颗 `ModuleChip`，key 仍是 `focus_preset_$m`），面板底下一行「当前这一轮 N 分钟；这里只改这一轮，默认值在设置里改」——把当前值写进说明，是因为四档固定胶囊和设置里能选的 5–180 分钟对不上，选过非四档的值时四颗都不亮，得有个地方能看出这一轮到底多长。盘下只留科目芯片与主按钮。

- 休息段里胶囊文案换成 `休息 5 分钟`，`onTap = null`：休息时长只能在设置里改，点它没有意义。
- 未开始时状态行从「$plannedMinutes 分钟一轮」改成「还没开始」，避免与胶囊重复。
- 胶囊 key `focus_plan_pill`，测试里 7 处 `focus_preset` 点击前补了「点胶囊开面板」。

### 二、表盘内刻度轴 + 游标

盘里在时钟下方加一条 116×24 的刻度轴（`CustomPaint`，`_DialTicksPainter`）：1px 淡基线 + 11 根刻度（每 5 根一根长刻度），已走部分压一条 1.4dp 亮线，末端一条 2.4dp 竖线 + r=3 圆点当游标，位置按 `progress * width` 取并 `clamp(1.5, width - 1.5)`。环形进度与刻度轴共用同一个 `accent`，休息段整体换绿（`0xFF25A26B`）。`shouldRepaint` 只比 progress / accent / track，逐帧不重建。

### 三、设置从底部抽屉升为整页

新建 `lib/focus/pages/focus_settings_page.dart`：`ModuleTopBar(title: '专注设置', subtitle: '时长选完点确定，开关即时生效')` + 四个分组（『这一轮』『每天目标』『跑完怎么走』『结束提醒』），每组一张 `ModuleCard`，组名右侧配一句口径提示。改值即落盘（`_apply` 先 `setState` 再 `FocusStore.updateSettings`），不再有「取消 / 保存」两颗按钮 —— 抽屉形态里最容易点错、也最容易让人以为不点保存就不生效。

- 时长类三行（默认专注时长、默认休息时长、一天想专注多久）已从芯片改成行式 + 滚轮，见下一节；三档的「休息多久」原排一行。
- 从设置返回、且当前没在跑，把这轮时长重置为设置里的默认值，并清掉残留现场。
- 页面用 `SingleChildScrollView + Column` 而不是 `ListView`：`ListView` 懒加载会让 `ensureVisible` 在「试一下结束提醒」尚未构建时找不到目标（抛 `Iterable.single`）。
- 原来的 `_FocusSettingsSheet` / `_ToggleRow` 已从 `focus_page.dart` 删掉。

### 顺手修的同源缺陷

`ModuleActionButton`（空态渐变主按钮）文字写死 `Colors.white`，黑白深色下渐变两端都是 `#EDEDED`，白底白字。改用 `AppPalette.inkOn(palette.brandBlue)`，与二十五轮补二的勾色同一套口径。

### 测试与验收

`flutter analyze` 无问题；`flutter test` 545 项全过（`test/focus_test.dart` 25 项）。装机逐屏截图：胶囊与刻度轴、计划面板、设置整页两屏；实跑一分钟，像素采样游标 x 384..401、轴左端 x 370，确认游标随进度右移。


<a id="sec-50"></a>
## 1.1.4+13 二十七轮补：设置里的时长改成行式 + 滚轮

用户不喜欢设置页那排时长胶囊，给了参照图：另一款专注 App 的「专注设置」整页，以及它底部弹出的「专注时长」滚轮。

借的三样：时长类设置改成「名字 + 当前值 + 箭头」的行、点行弹滚轮；滚轮上方一颗「恢复默认」、下方「取消 / 确定」；滚轮只改值，点确定才落盘。没借的：米白网格纸、黄色开关、宋体标题，以及那页顶上「优化设置 / 前往」那一行——那是原 App 的自启动白名单引导，本项目走「落盘 + 到点闹钟 + 回页面补记」，不需要这个入口。

一处必须处理的冲突：滚轮要点确定才生效，而页面副标原先写着「改了就生效，不用点保存」。副标改成「时长选完点确定，开关即时生效」，把两类控件的口径分开写。

范围（用户把这三个数交给这里定，按「不易设错又能覆盖真实用法」取）：

- 默认专注时长 5–180 分钟、步长 1、恢复默认 25。
- 默认休息时长 1–60 分钟、步长 1、恢复默认 5。
- 一天想专注多久 30–600 分钟、步长 30、恢复默认 120；滚轮项按 `FocusEngine.durationText` 显示成「1 小时 30 分 / 2 小时」。

一轮没按 5 分钟一档：番茄式的 25 上下浮动本来就是一分钟一分钟调（22、28 这类），按 5 走只能选 20/25/30，用户得迁就档位；176 格在 44dp 一格、176dp 视窗下滚起来不费劲，快滑带惯性，够用。

实现（`lib/focus/pages/focus_settings_page.dart`）：

- `_ValueRow`（key `focus_set_minutes_row`、`focus_set_break_row`、`focus_set_goal_row`）：15sp w600 名字 + 13sp 值 + `chevron_right_rounded`，整行可点。
- `_showNumberPicker`：`showAppSheet<int>` + `ListWheelScrollView.useDelegate`（key `focus_picker_wheel`），itemExtent 44、perspective 0.0032、diameterRatio 1.45、`FixedExtentScrollPhysics`；选中项 20sp w700 取 `textPrimary`，其余 15sp `textTertiary`；标题行右侧「恢复默认」用 `controller.animateToItem` 滚回默认值；底部 52 高「取消 / 确定」（key `focus_picker_cancel`、`focus_picker_ok`），取消 pop 空值，确定 pop `min + index * step`。
- `_pickMinutes` / `_pickBreak` / `_pickGoal` 各自 await 结果，非 null 才 `_apply` 落盘，值随即回写到行上。
- 删掉 `_FieldBlock`、`_ChipCell`、`_goalSteps`，设置页不再有胶囊。

计划面板仍是四颗固定胶囊（用户明确不换滚轮）。四档之外的当前值（比如设置里设成 30 分钟）会让四颗都不亮，所以面板底部那行补上当前值：`当前这一轮 N 分钟；这里只改这一轮，默认值在设置里改`。

测试：`test/focus_test.dart` 新增 1 项——点「默认专注时长」行，取 `ListWheelScrollView` 的 controller 直接 `jumpToItem`（不用 drag 猜位移），确定后 `defaultMinutes == 27` 且行上显示「27 分钟」；再开一次、滑到 30 后点取消，断言仍是 27，取消不落盘。全量 546 项通过（原 545）。

验收（模拟器 1080×2400 / 360dp）：设置页三行值 + 箭头；点行弹滚轮（25 居中加粗，上下各露两项半）；滑一次到 27；「恢复默认」滚回 25；确定后行上变 30、返回专注页胶囊与表盘同步成「30 分钟一轮 · 休 5 分钟」与 30:00；目标滚轮项为「1 小时 30 分 / 2 小时 / 2 小时 30 分」，取消不落盘；再进设置按「恢复默认」+ 确定退回 25，胶囊与表盘同步回 25:00。


<a id="sec-51"></a>
## 1.1.4+13 二十八轮补：最近记录取 7 条、新建文件直进编辑页、换肤「全部」闪

用户拍了错题本「设置与备份」sheet 与专注设置页，问这么长的副标题符不符合 iOS，同时提了另外三件：最近记录要 6–7 条、认知树建完文件要直接进编辑页、首页「全部」换肤时又闪了。

iOS 那问没动代码：行 + 值 + 箭头这层结构就是 iOS 设置页的范式，Apple 也没有硬性字数规定；不吻合的是内容口径——现在每行副标题写得像说明文档（「用来确认渠道没被系统拦」「发不出来的话先看通知权限」），Apple 自己的设置里一行只讲这条做什么，排障和前提条件放在分组末尾的 footer 里。要压到 1–2 行还是维持现状，涉及十几个模块的文案统一，等用户定口径再改。

最近记录（`lib/search/search_service.dart`）：`recentEntries` 从「只取当天 3 条」改成跨天往回取 7 条（`take = 7`、`lookbackDays = 14`），逐天扫到凑满为止。首页是「最近记录」不是「今天记录」，只显示当天的会天天清零，翻看刚写过的东西反而翻不到。时间文案跟着改：今天 `09:12`、昨天 `昨天 09:12`、今年 `11月18日`、跨年 `2024/11/18`——光写 09:12 分不清是今天上午还是上周的。

新建文件（`cognition_tree_page._createNode`、`folder_detail_page._createChild`）：`addNode` 返回节点后，文件直接 `_openNode` / `_openFile` 推编辑页；文件夹照旧停在这一层。新建的便签是空白的，停在列表等于让用户再点一次才写得了字；文件夹相反，建完就停在这里，等用户自己决定往里放什么。

「全部」闪（第二次报）：根因找到了，不是重绘残影。这颗按钮是 `TextButton`，`Text('全部')` 没写颜色，靠 `TextButton.styleFrom(foregroundColor: palette.textSecondary)` 继承；而 M3 的 `ButtonStyleButton` 对 ButtonStyle 有约 200ms 的补间，换肤提交那一帧背景和 `Icon`（显式 palette 色）是瞬切新色的，文字却还在从旧色往新色掺——中间那几帧文字比谁都浅，看上去就是闪一下。改法是文字显式写 `color: palette.textSecondary`，和同行箭头走同一条时间线。

钉死它的测试（`test/theme_all_flicker_test.dart`，新增）：首页点换肤，每 60ms 采一帧，连续 18 帧，从 `RichText.text.style?.color` 读「全部」实际渲染色，断言框不动、颜色只允许新旧两档。修之前 1020ms 那一帧读到第三档色，修之后通过。这类问题已经报过两次，靠测试钉住，不靠口头说修好了。

连带 6 个测试适配：`flow_test`（两处）、`order_test`、`note_page_test`、`share_test`、`reorder_test` 在建完文件后先 pop 回列表，才继续原来的列表 / 脑图操作；`order_test` 第二个用例换名成 `Xm` / `Fm`，仓库是单例，前一个用例已占用了 `X` / `F`。全量 547 项通过（原 546）。


<a id="sec-52"></a>
## 1.1.4+13 二十五轮补二：黑白深色下打勾看不见

用户实拍：黑白深色的首页，打卡卡里那条已完成的项前面是一颗浅灰色实心圆，勾根本看不见。

根因不是好看不好看，是对比度。黑白方案的强调色 `brandBlueDark` 在深色取的是 `monoInk = #EDEDED`（近白），而勾一直写死 `Colors.white`。白勾落在近白圆上，亮度比 1.2:1，等于没有。浅色方案没这个问题——那边 `brandBlueDark` 是 `#1A1A1A`，白勾压上去很清楚；彩色方案也没问题，强调色都是中深调。

同一处毛病还有两个地方，一并修了：便签列表行的勾（`_MemoCheck`）、便签多选的点（`MemoSelectDot`）。后者的底色是 `brandBlue ?? palette.brandBlue`，黑白方案下同样是近白。

做法是在 `AppPalette` 加一个静态方法：

```dart
static Color inkOn(Color background) =>
    ThemeData.estimateBrightnessForColor(background) == Brightness.dark
    ? Colors.white
    : const Color(0xFF141414);
```

三处勾改成 `AppPalette.inkOn(底色)`，取墨色的依据从「写死白色」变成「压在上面的那个颜色有多亮」。

新增 `test/palette_ink_test.dart` 3 项兜住：黑白深色下近白圆上的勾必须取深墨且对比大于 10:1；黑白浅色下近黑圆上的勾仍为白色；彩色深色下保持白勾。`flutter analyze` 无问题，`flutter test` **545 项通过**（原 542 + 3）。

端上验证（emulator-5554，黑白 + 深色，1080×2400）：打卡项 `study` 已完成后，圆是浅色实心、深色勾，清楚可辨；便签页多选两条，蓝色和紫底的勾都正常。

<a id="sec-53"></a>
## 1.1.4+13 二十五轮：最近记录按类型配图标、全站轻提示改成浮起胶囊

两件都是实机看出来的。

### 一、最近记录：图标从「按模块」改成「按类型」

二十四轮换排版时留了一条边界：图标还是按模块取，随手记和日记同属 memo，两行必然都是同一支笔，参考图里那种「一眼分出类型」没做到。

新增 `_typeIcon(entry)`：`quick` → `edit_note_rounded`（笔加横线）、`diary` → `auto_stories_rounded`（摊开的书）、`note` → `account_tree_rounded`（树形）；其它 tag 回落 `entry.module.icon`。这三个和首页三格里的随手记、日记图标是同一套，来回切页面不会认成两个东西。

### 二、轻提示：从贴底通栏条改成浮起胶囊，并从 Scaffold 搬到 rootOverlay

用户给了三张实拍：图 1 打卡页的「已取消打卡」、图 2 学习专注页的「已发一条测试提醒，下拉通知栏看看」——两条都贴死屏幕底、左右 0 边距、圆角只有上半截看得见；图 3 首页那条「再滑一次退出」是浮起来的胶囊，宽随文字、水平居中、左右内边距相等。后者是用户认的样式。

两个根因：

1. **形态**：`appSnackBarTheme` 从来没设 `behavior`，SnackBar 走默认 fixed：贴底、左右 0 边距、14 的圆角被屏幕边缘裁掉下半。
2. **层级**：所有提示都走 `ScaffoldMessenger.of(context)`。它是 MaterialApp 级的单例，渲染在底下那页的 Scaffold 里；设置抽屉（`showModalBottomSheet`）和对话框都是叠在上面的另一层，提示直接被盖住。这就是「点了『试一下结束提醒』，以为没反应，把抽屉往下滑才看见」的原因。这不是样式问题，调 `behavior` 和 `margin` 治不了。

做法：新增 `lib/widgets/app_toast.dart`，入口是 `AppToast.show(context, bar)`，**接收整个 SnackBar 对象**。这样 41 个文件的调用点只需要把 `ScaffoldMessenger.of(context).showSnackBar(` 换成 `AppToast.show(context, `，带 `action: SnackBarAction(...)` 的写法原样保留，不用挨个改结构。

- **层级**：插在 `Overlay.of(context, rootOverlay: true)` 上，永远在抽屉、对话框之上。
- **位置**：距屏幕底 = 有底栏 104 / 无底栏 80，再让开 `padding.bottom`（手势条）和 `viewInsets.bottom`（键盘）。有底栏的判断是 `context.findAncestorStateOfType<ScaffoldState>()?.widget.bottomNavigationBar != null`；抽屉、对话框里拿不到 Scaffold 时沿用上一次的判断。
- **形态**：`Center` + 左右各留 24 的外边距，胶囊自身 `padding` 18/11，`Row(mainAxisSize: min)`，宽度跟着文字走、最长折行不超过屏宽；圆角、描边、底色、字色、字重全部取自 `Theme.snackBarTheme`，与图 3 那条 `_exitPill` 同源。
- **时长**：固定 2 秒，不吃 SnackBar 默认的 4 秒；后到顶掉前一条——原来连点两下要排队，第二条得等第一条走完。
- **穿透**：没有 `action` 时外面包一层 `IgnorePointer`，点击直接穿过去，不挡底下控件。
- **节奏**：进场 180ms 淡入 + 6dp 上移，与图 3 一致；退场由计时直接收。
- **计时归谁**：`Timer` 放在 `_ToastView` 的 State 里（`initState` 建、`dispose` 取消）。第一版把 Timer 挂在 `AppToast` 的静态字段上，widget 测试里树 dispose 之后报 `A Timer is still pending`，一次挂掉 27 条测试。

### 补记：「全部 ›」的箭头要压到右边那条线

用户实拍指出最近记录右侧的「全部 ›」没和上面的卡片右缘对齐。在 1080 宽（约 2.81 px/dp）的手机上量：卡片与三格右缘 x=1035，三行金额右端 x=1031，而箭头可见右端只有 x=1010——往里缩了约 9dp。原因两段：`TextButton` 用了 `padding: EdgeInsets.symmetric(horizontal: 4)`，右侧那 4dp 把整组往左推；另一个是 chevron 字形在图标框里左右各带约 5dp 空白，15 号图标实际只画了中间那一条。改法：内边距改成 `only(left: 4)`，再把整组 `Transform.translate(Offset(4, 0))` 抵消字形留白，「全部」与箭头的间距不变。修完在 360dp 的模拟器上量：箭头右端 1027、金额右端 1028、卡片右缘 1031，三者落在 1dp 以内。

### 已知边界

- 便签页底部那排「随手记 / 待办 / 日记」不是 `Scaffold.bottomNavigationBar`，所以按「无底栏」算 80；它离那排按钮只剩 24dp，比 104 紧一档。
- 抽屉里沿用进入抽屉之前那页的判断：从主界面打开按 104，从模块页打开按 80。
- `main_page.dart` 那条「再滑一次退出」仍是自己的 `_exitPill`，常量与 AppToast 各写一份，没并成公共类（位置、内边距、圆角规则同源，将来动位置要两边一起改）。
- 全站替换是纯机械的：连续提示从「排队」变成「顶替」，`test/memo_test.dart` 里原先断言的「撤销窗口两秒」改成直接验证时间轴（一秒半还在、两秒后收走），不再依赖 `SnackBar.duration`。

### 验证

`flutter analyze` 无问题；`flutter test` **542 项通过**（原 538 + 新增 `test/app_toast_test.dart` 4 项：无底栏距底 80 且宽度小于屏宽并居中、有底栏距底 104、抽屉里触发时胶囊不在任何 Scaffold 之下、后一条顶掉前一条）。`flutter build apk --release` 73.3MB 装机（emulator-5554，1080×2400 / 480dpi 即 360dp 逻辑宽）。

端上实拍：首页最近记录三行图标各不相同（树 / 书 / 笔）；学习专注页设置抽屉里点「试一下结束提醒」，提示浮在抽屉之上、水平居中、宽随文字，正是图 2 那个反例的场景；便签页左滑删除后的「已删除「memoone」 撤销」也是同一个胶囊，落在底部分类栏上方。

<a id="sec-54"></a>
## 1.1.4+13 二十四轮：工具行按格数平分、名片「寻」块加底、最近记录换排版

三件事，都是实机看出来的：新用户下载后工具行默认五个入口却空出一格；「我的」名片在黑白主题下「寻」只剩一个字；最近记录要按参考图改成「类型在上、内容在下」并给「全部」加箭头。前两件是缺陷，第三件是改形态。

### 一、工具行：不再固定 52dp，按实际格数平分整行

原来 `_QuickRail` 是一条横向 `ListView`，每项固定 52 宽、间距 2，「更多」用 `Stack + Positioned` 钉在右端（52 宽、右距 12），还带一条左竖线和一段 64 宽的渐变遮罩。整行算下来约 372dp：只在 360dp 逻辑宽刚好贴满，393–411dp 的机身右端会空出 20–40dp——看起来就是「少放了一个」。另外它有个历史毛病：补到 6 项时第 6 格会被右侧那 52 的预留裁掉。

改成 `SizedBox(height: 84)` + `Row`，每个入口一个 `Expanded`，中间留 2dp 间隔，「更多」并进同一行、同一款、不再有竖线和渐变。格数变了几格就分几份，行尾不会再剩半截。`_QuickItem` 去掉 `width` 参数改用 `SizedBox.expand`，点击区覆盖整个 84 高。

连带删掉 `quickOffset` 那一整套横滑同步：`HomePage` 的构造参数、`_quickScroll`、`_applyingQuickExternal`、`_reportQuickOffset`、`_applyExternalQuickOffset`、`_syncFromExternal` 里的两处调用，以及 `main_page.dart` 的 `_quickOffset` 字段和传参。它原本是给「更多」页那两份快捷栏对齐滚动位置用的，现在轨道不滚了，这套机制没有存在意义。

测试里那条「两份首页共用快捷栏滚动位置」换成「快捷栏按格数平分，六个入口加更多都落在行内」：物理 1080×2400 / dpr 2.625 = 411dp（就是用户那台机身），断言七个格子的中心都落在 rail 范围内、高度等于 84、rail 里不再有 `Scrollable`。

### 二、名片「寻」块：黑白下加一档真正的底

`_AppMark` 之前是 `scheme.primaryContainer` 底 + `onPrimaryContainer` 字，卡片底是 `scheme.surfaceContainer`。黑白配色的种子是 `#757575`，浅色下派生的 `primaryContainer` 落在 `#E8E8E8`–`#EEEEEE`，而卡底是 `#F2F2F2`——只差 4–10 级，肉眼直接合并，54 的方块整个消失。

第一版改成 `palette.iconTileBg`（跟全站图标块统一）。装上机量了一下：黑白浅色 `iconTileBg` 是 `#ECECEC`，对卡底 `#F2F2F2` 只差 **6** 级，实拍上仍然像「没有底」。所以又改了一档：

- 黑白主题下用 `palette.cardStroke`（浅 `#E6E6E6` / 深 `#2E2E2E`），与卡底差 **12** / **20** 级，和全站卡片的描边同层级，54 的方块立住了。
- 彩色主题继续用 `iconTileBg`——那是种子色薄化的方块，本来就分得开，不必加重。
- 字色一直是 `palette.textPrimary`。实测取色：黑白浅色 块 `#E6E6E6` / 卡 `#F2F2F2`；黑白深色 块 `#2E2E2E` / 卡 `#1A1A1A`；紫色浅色仍是淡紫块，未受影响。

### 三、最近记录：口径不动，只换排版

用户给了一张参考裁片：每行「圆角方块图标 + 类型大字 + 标题小灰 + 右侧值」，标题行右端「全部 >」。

先说清一件事：**只改排版会露出串行的类型名**。`recentEntries(take: 3)` 收的是 `tag ∈ {quick, diary, note}`（首页这块是「我最近写了什么」，账目、打卡归记录页）。所以照参考图那样把类型提到主行后，三条可能是「日记 / 日记 / 随手记」，参考图里的记账、待办不会出现。跟用户确认后，口径保持三种，只换视觉。

- 行结构改成：图标块 40×40（`palette.iconTileBg`、圆角 12、图标 19）→ 类型名（`_typeLabel`，14.5 w600 `textPrimary`，单行省略）→ 内容或标题（`entry.text.trim()`，11.5 `textTertiary`，`body` 为空时不渲染）→ 右侧值（金额优先，没有就 `HH:mm`，12 号，收入用 `brandBlueDark`）。
- `_typeLabel` 是新增的私有方法：`quick` 叫「随手记」、`diary` 叫「日记」、`note` 叫**「笔记」**。最后这个特意没叫「认知树」——工具行里已经有一个叫「认知树」的入口，两行同样四个字会撞在一起（`find.text('认知树')` 在四个测试文件里一次命中两个控件，这是实际挂掉过的地方）。
- 「全部」按钮右侧加 `chevron_right_rounded`（15，`textSecondary`），与参考图一致。

### 已知边界

- 七格平分在 360dp 逻辑宽上是每格 46.86dp（本次验收用的 AVD 就是这个窄屏）。格与格只剩 2dp 间隔，「认知树」这类三字标签宽度几乎顶满格子，视觉上比原来的五图标 + 竖线更密。用户那台 411dp 的机身是每格 52.4dp，与旧版的 52 基本一致，只是右端不再空 20–40dp。
- 最近记录图标仍是「按模块」而不是「按类型」：随手记和日记同属 memo，都是 `edit_note`；只有认知树笔记是 `account_tree`。参考图里日记、记账、待办三种图标各不相同，要那样得给这三个 tag 分别配图标，这轮没做。
- 行高按 12dp 上下内边距 + 40 图标算，约 64dp，比旧版（38 图标 + `entry.meta` 副行）略高，三条占 190dp 左右。

### 验证

`dart format` → `flutter analyze` 无问题 → 全量 `flutter test` **538 项通过**（含被替换的那条快捷栏测试）→ `flutter build apk --release` 73.3MB → `adb install -r` 装机。端上（emulator-5554，1080×2400 / override density 480 即 360dp 宽）逐项确认：工具行七个格子都落在行内、右端无空缺、「更多」与其它入口同款；造了随手记 / 日记 / 认知树笔记各一条后，最近记录三行按「类型在上、内容在下」排列，时刻右对齐，「全部」带箭头；「我的」页在黑白浅色、黑白深色、紫色浅色三态下「寻」字块都有明确的底。

<a id="sec-55"></a>
## 1.1.4+13 二十三轮：备份入口归位、空态给出路、认知树收成一个菜单、倒计时收行

起点是十一张实机截图。看完的结论是：功能都在，问题是入口重复、表单占地方、同一处出现两套「选中」含义。按「结构 → 表单 → 视觉」分四批改，四批都不动数据层（怎么存、怎么恢复一条没变）。

### 一、模块顶栏的「数据备份」收回「我的 → 数据与迁移」

打卡、学习专注、工时与工资、体重与训练四个页面的顶栏，原来各挂了一个备份按钮（`ModuleBackupButton`，图标 `inventory_2_outlined`，tooltip「数据备份」）。点开都是同一个 `showModuleBackupSheet`，导出的也只是本模块的 JSON。

问题不在这个弹层，在于入口重复：「我的 → 数据与迁移 → 备份与迁移」本来就有全量备份，各模块顶栏再挂一个单模块的，等于把一件事劈成五个门。iOS 的 nav bar trailing 位置本来就只放「这一页的动作」，备份是全局数据动作，不属于任何一页。

所以四页顶栏的按钮和各自的 `_openBackup` 全撤，`ModuleBackupButton` 类整体删除（原位留注释说明下线原因），`ModuleBackup.encode/decode/share` 与 `showModuleBackupSheet` 原样保留。

能力没有丢，因为备份页本来就覆盖全模块，恢复也支持按模块勾选（`restore_scope_dialog.dart`，勾选哪个就整体替换哪个）。顺手在备份页加了「单模块明文导出」一段四行：

- 打卡 / 工时与工资 / 学习专注 / 体重与训练；
- 每行一句副标说明导出的是这个模块的明文 JSON，可以单独查看或搬到别的设备；
- 底层仍是 `showModuleBackupSheet`，复用各 store 的 `backupJson` / `summary` / `restoreFromJson`，没有新增一套导出逻辑。

现在一个模块的数据只有两个出口：要加密全量去备份中心，要明文单模块从备份页进。

### 二、空态不再只写「点右上角 [+]

`ModuleEmpty` 原来只有标题和一行 hint，hint 里写「点右上角 [+] 记一个班」这类指引。这条指引在两个地方不成立：横屏、分屏、平板上，右上角的加号可能根本不在当前可视区；另外它把「要做什么」交给读者自己翻译成动作。

所以给 `ModuleEmpty` 加了可选 `Widget? action`（有 action 时 hint 下留 20 间距再接按钮），另加一个 `ModuleActionButton`（渐变胶囊：46 高、圆角 999、左右内边距 28、`brandBlue → brandBlueDark`、14 号 w600 白字、品牌色投影）。

落地的三处空态：

- 工时与工资：主按钮「记一个班」，hint 改成「记一个班，时薪和加班会按工时算出」；
- 体重与训练·体重：主按钮「记第一条体重」，hint「记一条，趋势线就开始画」；
- 体重与训练·训练：主按钮「记第一组训练」，hint「记一组，当天的训练会归到日期下」。

打卡页的空态本来就有按钮（`_GradientButton`），这次只是把它换成共用的 `ModuleActionButton`，key `checkin_empty_add` 不变，本地那个私有类删掉。

顺带把 `ModuleTopBar` 的返回图标从 `Icons.arrow_back` 换成 `Icons.arrow_back_rounded` —— 20 处调用一起跟着变，圆头箭头和这套圆角卡片是同一族。

### 三、认知树的「⋯」和齿轮合成一个菜单

认知树页顶栏原来右侧挂着四个图标：⋯、齿轮、主题切换、脑图切换。其中 ⋯ 开一个「功能选项」底部面板（创建自定义树结构 / 切换已创建的树 / 导出这棵树 / 导入树文件），齿轮开另一个面板（默认进入的树 / 重命名当前树 / 删除当前树）。

两个面板里的七件事全是「对树整体」的操作，没有一件是「这一页的动作」，拆成两个入口只是为了不把面板撑长。实际用起来的成本是：要找「重命名」得先记得它在齿轮里而不是 ⋯ 里。

现在收成一个 `PopupMenuButton<String>`（key `tree_menu`，tooltip「树管理」，贴着图标下方展开），七项按语义分三段，中间两条 8 高的分隔线：

1. 创建新的树 / 切换已有树；
2. 导出这棵树 / 导入树文件；
3. 设为默认进入的树 / 重命名当前树 / 删除当前树（红字 w600）。

配套新增 `_menuItem`（18 号图标 + 10 间距 + 13 号文字）和 `_onTreeMenuSelected`（七个 case 分别 await 原来的 `_createTree` / `_showSwitchSheet` / `_exportCurrentTree` / `_importTree` / `_showSwitchSheet(forDefault: true)` / `_renameTree` / `_deleteTree`）。`_showActions` 与 `_showSettings` 两个方法连同原来的底部面板一起删掉；`_showCreateSheet`（FAB「新建」那个两项面板）和 `_showSwitchSheet` 保留。

危险项压到最后并标红，是这一轮唯一为「手滑」改的地方。

### 四、倒计时新建页：重复从七颗胶囊收成一颗下拉

新建条目页的「重复」原来是 `Wrap` + 七颗胶囊（不重复 / 每天 / 每周 / 每月 / 每年 / 每年农历）。七颗在 411dp 宽度上排不下，「每年农历」必被挤到第二行 —— 一个只有七个互斥选项的字段，硬占两行还把下面「分类」「计数口径」往下推。

现在这一行只有一颗 `CountdownSelectPill`（key `cd_repeat_open`），label 显示当前选中的规则，点开是 `showAppSheet` 底部面板（标题「多久重复一次」，七行 `SheetRow`，当前项打勾）。七项各自的 key 仍是 `cd_repeat_<name>`，只是从页面搬进了面板。

同页的「分类」有另一个问题：五颗胶囊的选中底色跟着分类自己的颜色走（生日粉、节日金、工作蓝、生活绿、学习紫），而「重复」的选中是品牌色。同一页里出现两套「选中」含义 —— 到底是「这一项被选中了」，还是「这一项代表某个分类」？

现在 `CountdownChip` 的选中色恒用 `palette.brandBlue`，分类色退成标识：选了某个分类色时，在文字前画一颗 6px 圆点。这样选中语义只有一套，分类的差异仍然看得见。

五颗胶囊原来还差一点排不进一行：`Wrap` 间距 8、`CountdownChip` 左右内边距 12，五颗加起来超出 360dp 的可用宽度。间距收到 6、内边距收到 10，实机上「生日 / 节日 / 工作 / 生活 / 学习」落在同一行，右侧还剩约 19dp 余量。

### 五、三处视觉细节

- 便签卡片的类型圆点删掉。卡片标题前原来有一颗 6px 圆点（速记紫 / 待办金 / 日记蓝），但卡片底部已经写着「待办 · 18:09」「日记 · 22:07」，标题前那颗点是重复信息；而且紫金蓝是全 App 唯一一组不在暖色板里的颜色。`MemoKindDot` 类本身保留，筛选胶囊、表头、详情页、回收站还在用（那些地方没有了类型文字，圆点是唯一标识）。
- 认知树列表卡压矮一点。图标块 36 → 32、上下内边距 14 → 12，整张卡从 64 高变成 56 高，和「我的」页那套列表行同一节奏；一屏能多看一条。
- 体重页空态不再挂单位。原来空值是「—」加一个小号「kg」，读起来像半个读数；现在空态只留一个降色的「—」，有数了才把「kg」接上去。

### 六、测试与构建

三处用例跟着界面改动同步：

- `countdown_page_test.dart` 原来直接点 `cd_repeat_everyYear`，现在先点 `cd_repeat_open` 打开面板再选；
- `backup_ui_test.dart` 因为备份页多了一段，滚动量变了，点「导出加密备份」前补 `ensureVisible`，否则会点到滚动边界外；
- `module_backup_test.dart` 不依赖顶栏按钮，未改。

`flutter analyze` 无问题，`flutter test` 536 项全过，release 包 73.3MB。

### 七、这轮明确没做

- 顶栏不再往「一行三个图标」的方向加：打卡/专注留着设置与加号，够用；
- 不做「树管理独立页」：七项都在菜单里，再开一页是给七个动作加一层导航；
- 倒计时新建页不整页改 `Form`：现在的字段是胶囊和卡片，不是文本框，套 `Form` 只多一层校验管道；
- 认知树删除的二次确认保留：那一步删的是整棵树的节点和图片引用，不可恢复。

### 八、首启零数据：概览四格不再消失

朋友刚装好，记录页只有「时间线 + 今天还没有记录 + 补一笔记录」，概览四格和时间线右侧的筛选图标都不见了。

原因不是故障，是两条显式规则：`if (hasSummary)` 把整块 `_SummaryCard` 关掉（`_hasSummary` 要求区间内 entries 非空或任一指标大于 0）；`showFilter: snap.entries.isNotEmpty` 关掉时间线右侧的筛选图标。

筛选图标那条保留：零数据时五个按钮点下去只会得到「这段时间没有这一类」，而那时用户找不到取消筛选的入口。概览四格那条改掉，因为它不只是四个数字，还是四扇门（专注、待办、结余、条目）。更具体的漏洞在「待处理 N 项」：有人今天只建了待办没勾，`todoDone` 仍是 0，概览整块消失，这条唯一有数的信息跟着没了。

改动全在 `lib/search/today_page.dart`：

- 去掉 `hasSummary` 变量、`if (hasSummary)` 包裹和 `_hasSummary()` 函数，四格常驻；
- 条目格零条时数值降为三级文字色，副标从「0 天有记录」改成「还没有记录」；
- `_SummaryMetric` 加可选 `detailColor`，待办格有未完成项时把「待处理 N 项」压深一级 —— 点亮的是待处理，不是恒为 0 的「完成」；
- 结余格原本就是「—」加「暂无收支」，不动。

零数据首屏现在是四格 → 时间线 → 空态 → 补一笔记录。2400 高的实机上补笔卡仍在首屏内，更矮的屏要往下滑一次。

新增 `test/today_empty_summary_test.dart` 两条：零数据下四格都在、筛选条不在、「还没有记录」出现；只建未完成待办时「待处理 1 项」可见。`flutter test` 538 项全过，release 包 73.3MB。
<a id="sec-56"></a>
## 1.1.4+13 二十二轮：日记排版并入认知树文件页、撤销提示 2 秒、退出提示改胶囊

三条都是实机看出来的观感问题，改动集中在三个文件。

### 日记编辑页的排版改成跟认知树文件页同一套

同一份富文本编辑器（`NoteEditor`），两个入口原来是两套排版参数：日记用 22 的左右边距、28 号标题、`isCollapsed`，认知树文件用 18、19 号、`isDense`。摆在一起看，日记那边就是「标题一大坨、跟下面的时间糊在一起」。

统一到认知树文件页那套（`file_detail_page.dart` 是基准）：

- 左右边距 22 → 18，正文 `NoteEditor(contentPadding: 18)`；
- 标题 28 → 19，`FontWeight.w700`，去掉 `height: 1.2`；
- 「标题」占位的提示字同步 19 号、`textTertiary`，不再额外压 0.6 透明度；
- 标题输入框 `isCollapsed` → `isDense`，和认知树文件页同构（边框内边距、行盒高度都跟那边一致）；
- 元信息（「11月18日 上午7:56 ｜ 70字」）上间距 3 → 4。

实测标题、时间行、正文的左边缘是同一条线，标题与时间行之间约 13.7dp，不再挤。

### 删除后的「撤销」提示 2 秒收起

`memo_page.dart` 里两处 `SnackBar`（单条左滑删除、多选批量删除）原来都没写 `duration`，走 Material 默认的 4 秒；而且带 action 的 SnackBar 在无障碍环境里根本不自己计时。

现在两处都写死 `duration: Duration(seconds: 2)`，并把 `showSnackBar` 的控制器接住，另加一个 `_closeBarLater`：2 秒后 `bar.close()`，不管系统计不计时都收。

### 「再滑一次退出」的提示条改成居中胶囊

原来是一条满宽条（左右 16 的 margin、没有 padding），六个字铺满 411dp 的屏，所以看着「空、还偏下」。

第一版先换成 SnackBar 定宽 168 的短胶囊，实机一看左边贴、右边空：SnackBar 的宽度是写死的，文字在里面左对齐，多出来的宽度全堆到右边，左右内边距根本不一样。

所以这条不再走 SnackBar，改成自己画的胶囊（挂在 `MainPage` 外层 `Stack` 的底部居中）：宽度跟着文字走、左右内边距各 18，换字号两边也等宽；底边距 104，进场上浮淡入 180ms，2.5 秒窗口一到自己收掉（和「两次返回」是同一个计时）。

两个坑要记：

- 胶囊在 `Scaffold` 外面，`Text` 拿到的是 `WidgetsApp` 的兜底样式，实机表现为白字带双下划线、字体也不对 —— 得套一层 `Material(type: MaterialType.transparency)`；
- 底色、圆角、描边、字色全部从 `snackBarTheme` 取，改皮肤时它跟着变，深色下靠 1px 描边和背景分开。

### 记录页时间线右侧的筛选图标换了顺序

原来是「账单 → 专注 → 待办 → 记录 → 全部」，理由是账单纯最常用放最左、「全部」压最右当复位键。实机上这个排法的问题很明显：进记录页默认就停在「全部」，可高亮块在最右边，眼睛得横穿整行才找到自己现在在哪一档。

现在按「全部 → 记录 → 待办 → 专注 → 账单」排，默认档在最左，往后按常用程度递减。

改动只在 `_TimelineFilter` 的枚举顺序 —— 图标行的排列、点击热区、`today_filter_<name>` 这些 key 全部由 `.values` 生成，顺序一变整排跟着变；键名不变，所以用 key 定位的用例不受影响。

### 顺手没改的

详情页（点开一条日记看到的那页）标题保持 26 号没动。那一页是卡片式阅读视图、标题下面没有时间行，跟着编辑页降到 19 会让标题和 16 号的正文几乎同级，层级反而变弱。

### 测试与构建

`memo_diary_editor_test.dart` 新增一条用例，断言日记标题 19 号、w700、正文边距 18；`memo_test.dart` 两处删除用例补上 `SnackBar.duration == 2s` 的断言，并推进 3 秒确认提示条真的消失。`flutter analyze` 无问题，`flutter test` 535 项全过，release 包 73.3MB。

<a id="sec-57"></a>
## 1.1.4+13 二十一轮：返回双击退出、最近记录收口、认知树可见、换肤不闪、记录倒序

这一轮是六条实机反馈一起改的，其中四条是行为口径、两条是肉眼可见的闪。

### 返回改成「滑两次才退」

原来在首页滑一次边缘就直接退出应用，误触代价太大。现在 `MainPage` 外面包了一层 `PopScope(canPop: false)`，把系统的返回手势先接住，自己判：

- 第一次：只弹一条 floating 提示「再滑一次退出」，不退出。
- 2.5 秒内再滑一次：`SystemNavigator.pop()`，正常退出。
- 超过 2.5 秒：重新计时，还只是提示。

窗口用 `_exitWindow = 2500ms`，时间戳记在 `_exitArmedAt`。提示条走全局 `snackBarTheme`（深灰底白字，和删除撤销那条同一套皮肤），`margin` 底部留 84，浮在底栏上方不压导航。

### 「最近记录」只收写下来的东西

首页这块原来直接取 `SearchService.today().entries` 的前三条，于是打卡、账目、待办完成、专注都会混进来，实质变成第二份「记录页」。

问题在于 `today()` 被今日页、日回放、周/月复盘共用，不能在里面过滤。做法是给 `TodayEntry` 加一个机器可读的 `tag`（`'note'` / `'quick'` / `'diary'` / `'todo'` / 各模块名），另开一个只给首页用的入口：

```dart
SearchService.recentEntries({DateTime? day, int take = 3})
```

内部按 `{'quick', 'diary', 'note'}` 过滤，再 `.reversed.take(3)`。`meta` 是给人看的文案、随时会改，判类型只读 `tag`。

### 删掉认知树笔记，首页不再留着那条

根因不在首页，在数据层：`TreeRepository` 不是 `ChangeNotifier`，一个通知都不发，首页 `_data` 里也没有它，所以认知树的增删改对首页完全不可见——只有杀掉重进才会变。

给仓库加了一个变更信号：

- `final ValueNotifier<int> revision = ValueNotifier<int>(0)`；
- 所有写操作最终都落到 `_persist()`，在那里 `revision.value++`，等于一处自增覆盖增/删/改/移动全部路径；
- 首页 `_data` 的合并列表末尾接上 `TreeRepository.instance.revision`。

### 换肤那一下不再闪

`MainPage` 换肤是「两套场景叠放 + 圆形裁剪扩散」：扩散铺满那一帧撤掉上层、提交主题。问题出在提交与 `MaterialApp` 重建之间有一帧空档——上层已经撤了，底层还在用旧配色，整屏就闪回一次旧色。次要因素在底栏：`_TabItem` 的 `AnimatedContainer` 有 180ms 过渡，换肤时它会自己再补间一遍颜色。

- 提交帧改成：`ThemeStore.setDark(target)` → `setState(_revealing = false; _iconDarkOverride = null; _visualDark = target)` → `_reveal.reset()` → `_syncTick.value++`，再用 `addPostFrameCallback` 清掉 `_visualDark`。空档帧里 `_isDark` 仍然是目标值，不再退回旧值。
- 底栏 `AnimatedContainer` 的 key 改成 `'tab_disc_${dark}_${palette.brandBlue.toARGB32()}'` ——**故意不含 selected**。配色一变就换 key 重建，补齐直接落在目标色；选中态切换仍保留 180ms 过渡。
- 另外注册了 `ThemeStore.instance.mode` 的监听：非动画期间（比如在「我的」直接改档位）清掉 `_visualDark`，避免残留。

### 太阳图标态下改浅色，按钮背景回到自己的颜色

`_iconDarkOverride` 原本在动画完成时被写成 `target` 并永久留着。「我的」页的外观三档是直接 `ThemeStore.setMode(...)`，不走首页那个按钮，override 就再也不更新——按钮拿旧值决定底色，和实际主题脱节。

现在 `_iconDarkOverride` 的语义收窄成「只在动画那 900ms 里作数」，动画一结束立刻置空，按钮回到 `committedDark = _isDark`。

### 「记录」页时间线改成倒序

`_PeriodTimeline` / `_Timeline` 本身不做内部排序，直接按传入顺序分组渲染，所以只改 `today_page` 的 `shownEntries`：先按类型筛，再整体 `.reversed.toList()`。日期从新到旧，同一天里晚的在上；全天条目（打卡这类没有具体时刻的）自然落到当天组的末尾。

### 验证

- `dart format` + `flutter analyze` 干净，全量 **534 项通过**（上一轮基线 529，本轮新增 5）。
- 新增 `test/exit_confirm_test.dart`：mock `SystemChannels.platform` 捕获 `SystemNavigator.pop`，从 `SystemChannels.navigation` 发 `popRoute` 模拟系统返回。①第一次只提示、窗口内第二次退出；②超过窗口只重新提示。窗口按真实时钟算，`tester.pump` 推不动它，第二条用例用 `tester.runAsync` 真等 3 秒。
- 新增 `test/theme_no_flicker_test.dart`：①铺满那一帧底栏容器色就等于新 `surfaceContainer`、选中底片等于深色口径的 0.18，再等一轮也不动；②从 `ThemeStore.setMode` 改档位后，首页主题按钮的 `dark`、图标与底色都跟着变。
- `test/search_test.dart` 加一条：首页最近记录每条 `tag ∈ {quick, diary, note}`，不含打卡/账目/专注，不含 `todo`，长度 ≤ 3、时间递减。
- release 73.3MB，`adb install -r` 装机（emulator-5554）后逐条验收：最近记录只剩「Today · 日记」，打卡 rrr 不再出现；新建「treenote」后首页多一条「笔记 · 认知树」且排在最前，长按删除并确认后回首页该条已消失、记录条数 3 → 2；记录页 Today（07:56）排在 rrr（全天）之前；第一次返回弹「再滑一次退出」、连按两次退出到桌面；深色态进「我的」点「浅色」回首页，主题按钮回到白底月亮。

### 已知边界

- 认知树的删除保留了二次确认弹窗（「『treenote』会被删除，无法恢复」）。之前定的「删除不弹二次确认」只针对便签列表左滑那一套，这里没动。
- 记录页倒序后，没有具体时刻的条目（`time == null`）会从末尾跑到最前，落到「未标日期」组；现有数据里没有这类条目，先按结构正常处理。
- 换肤不闪是结构修复加测试断言，连拍 8 帧仍抓不到异常帧——真机肉眼复核仍是最可靠的验收方式。

<a id="sec-58"></a>
## 1.1.4+13 二十轮：日记编辑页排版向「大标题 + 元信息」对齐

实机反馈的原话：「便签里面的日记，整体看起来有点小气……标题、时间、内容的排版，看起来就很舒服，我希望便签里面的笔记的文字排版可以跟图一里面一样，文字大小显示间距都要一致」。附图是一个空白编辑器：大号灰标题占位「标题」，紧跟一行「11月18日 下午3:28 ｜ 0字」，下面才是正文。

原来的日记页是「18 号标题 + 一条 1px 分隔线 + 10dp 间隔 + 正文」，日期在顶栏副标、字数在底部右下角，底部还有一句「同一天可以写多篇，按日期归档」。三层信息被拆到三个地方，标题又只有 18 号，整页看着就散。

按图对齐成一条竖线三层的结构：

- **标题 28 号 / 字重 700 / 行高 1.2**，占位词从「标题（可以不写）」缩成「标题」，占位色用 `textTertiary` 掺 40% 透明——原色太深，和图里那种浅灰占位差一截。标题敲完回车仍然直接落正文。
- **元信息行**：`MemoEngine.diaryStampText` 新增 12 小时制文案（`11月18日 下午3:28`，小时不补零，午夜显示「上午12:05」、正午显示「下午12:40」），后面接细竖线 `|` 和 `$chars字`。12 号、行高 1.4、`textTertiary`。时间固定取创建时间——打字时不会跟着跳，和后端 `createdAt` 也对得上。
- **去掉标题与正文之间那条分隔线**，元信息行距标题 3dp、正文距元信息 10dp。这两处不是拍的：图里标题底到时间约 20px、时间底到正文约 63px（1080 宽），换算到 393dp 屏是 7dp 和 23dp；Flutter 的行盒本身带上下余量，所以写 3 和 10 落到屏幕上刚好是这个观感。
- **左右内边距 18 → 22**，标题、时间、正文三条左边缘重合成一条线。`NoteEditor` 加了 `contentPadding` 参数（默认 18），插入图片的宽度按 `屏宽 - 2×contentPadding - 4` 算，22 下图片和文字仍然左右对齐；认知树文件页不传，行为不变。
- **底部那行小字整块删掉**：字数已经进元信息行，说明文案只在这里出现过一次，删掉后页面下沿只剩键盘上方的工具条。

### 已知边界

- 列表点进去的「详情页」（`memo_detail_page`，只读态）同步到 26 号标题、16 号正文 / 行高 1.65、标题与正文间距 12dp，从列表点开再点「编辑内容」不再有字号落差。它比编辑页小 2 号：卡片里还有类型点和状态芯片，同号会压过卡片本身的层级。
- 图里正文占位是「开始书写或 [创建思维笔记]」，我们仍是「在这里写内容…」。占位文案在两个编辑器（日记 + 认知树文件）里共用，改一处会同时改两边，这轮没动。
- 图里顶栏只有返回和三个图标、没有页面名；我们保留了「日记」+「已自动保存」+ 分享，信息架构不变。

### 验证

`memo_test` 加一条：元信息行 15:28 → 「下午3:28」、00:05 → 「上午12:05」、12:40 → 「下午12:40」。`flutter analyze` 无问题，`test/memo_test.dart` 31 项通过，release 73.3MB 装机。端上比对：空白态三层位置与图一致（标题字身约占屏宽 6%、时间行 2.5%、正文 3.4%）；录入 70 字两段正文后行距 1.65 不变；浅色 / 深色两套配色下标题、时间、正文的层级都成立；键盘收起后底部不再有那行说明。
<a id="sec-59"></a>
## 1.1.4+13 十九轮：全站提示条统一皮肤 + 跳页即清

十八轮交付后我留了一句「全局 SnackBarTheme 是浅色底，深色主题里对比仍然很跳」。查证结果：项目里从头到尾没有 `snackBarTheme` / `SnackBarThemeData` 配置，`lib` 下零命中，颜色一直吃 Material 3 默认的 `colorScheme.inverseSurface`——深色主题下反色翻成浅灰底深字，在这些 `#0B0B0D` / `#1C1C1E` 的深灰卡片之间，一条提示条像贴上去的白纸条。影响面是 `showSnackBar` 分布在 40 个文件共 61 处，其中只有 7 处写了 `SnackBarBehavior.floating`，剩下 54 处都是默认 fixed。

两条路：全局一处主题定义，61 处一起生效；或者 40 个文件逐个传 `backgroundColor`。选了前者。

- `app_theme.dart` 加顶层函数 `appSnackBarTheme(p, brightness)`，两套主题都钉成深灰底白字：深色 `#2C2C2E` 底 / `#F2F2F7` 字 / `#3A3A3C` 描边 / elevation 0；浅色 `#24272E` 底 / `#F4F5F7` 字 / `#373B44` 描边 / elevation 6。共用 14dp 圆角 `RoundedRectangleBorder`，正文 13.5 号、行高 1.35，动作文字取亮化后的品牌色（深色往白 lerp 50%、浅色 35%），所以在深灰底上「撤销」这类按钮不再是压暗的紫。
- `buildAppTheme` 末尾挂 `snackBarTheme:`，全站一次性生效，没有逐个改调用点。

顺带处理上一轮实测看到的现象：从便签页删完再返回首页，那条「已删除「xxx」」还挂在首页上。原因是 `ScaffoldMessenger` 挂在 `MaterialApp` 级，`push` / `pop` 不会清它。`main.dart` 加了一个 `SnackBarScopeObserver`（`NavigatorObserver`），在 `didPush` / `didPop` / `didRemove` / `didReplace` 里调 `hideCurrentSnackBar()`——提示条从此只属于它出现的那一页，翻页就收掉。便签页 `_openTrash` 里那句手动 `hideCurrentSnackBar()` 保留，无害且多一层保险。

### 已知边界

- fixed 形态（54 处）现在是「上圆下方」：14dp 圆角只在顶部可见，底部贴屏幕边缘被裁掉。Material 3 的 fixed 本来就是贴底形态（默认 4dp 圆角同样被裁），判为可接受，没有改成 `insetPadding` 把 fixed 全变成浮起——那会让长文案在 361dp 宽度里多折一行。
- 提示条只按导航层清了跳页；同页内多个提示叠着弹（例如连续删两条）仍是 Flutter 默认的排队行为，没改。

### 验证

`dart format` → `flutter analyze` 无问题 → 全量 `flutter test` 528 项通过 → `flutter build apk --release` 73.3MB → `adb install -r` 装机。端上确认：深色左滑删除后提示条是深灰底白字、14dp 圆角、浮在底部按钮上方；切浅色后同一条位置与形态不变、底色仍是深灰不再刺眼；打卡页 fixed 形态的「今天全部完成」为贴底抽屉，白字清晰；从便签页删除后按返回回首页，首页不再出现那条提示条。
<a id="sec-60"></a>
## 1.1.4+13 十六轮：日记改用认知树文件那套富文本编辑器

实机反馈的原话：「便签里面的日记能不能像认知书里面的文件一样，能插入图片、文字样式编写，上一步，下一步，分享，反正就是拥有认知树文件的所有功能」。

以前日记页只有一行标题加一块纯文本输入，`MemoItem.text` 直接存 `\n` 分隔的段落。这轮不新造编辑器，直接把认知树文件页那套搬过来（`NoteEditorController` + `NoteEditor` + `NoteToolbar`）：

- 正文换成 Quill：标题 H1/H2/H3、加粗/斜体/下划线/删除线、引用、无序/有序列表、左中右对齐、十六色文字、清除格式，撤销/重做就是「上一步/下一步」，都收在键盘上方那条工具条里——点「文字」展开两排，再点收起。
- 插入图片：工具条「图片」→ 底部弹「从相册选择 / 拍照」→ `ImageService`，原生落盘到应用私有目录再回传绝对路径，写进文档的 `image` 块。宽按正文宽等比，点图看大图、长按是替换/删除菜单，跟认知树文件完全一致。
- 分享：顶栏右上角那个按钮 →「以文字形式分享」（标题 + 正文纯文本）/「以图片形式分享」（复用 `NoteSharePreviewPage`，整篇渲成一张长图再交系统分享面板）。
- 存储：日记正文改存 `#xunji:doc:2:` 前缀的块 JSON，和认知树文件同一个格式。老纯文本日记不用迁移——`NoteDoc.fromContent` 没前缀就按 `\n` 拆段，读到什么写回什么；第一次编辑之后才写成新格式。

为了让「界面上永远看不到存储格式」，`MemoItem` 加了个 `body` getter（`NoteDoc.fromContent(text).toPlainText()`），`displayTitle` / `remainder` 全部改成基于它，并顺手改了三个读取点：便签导出 CSV 的正文列（`memo_export.dart`）、详情页正文（`memo_detail_page.dart`）、全局搜索的 memo 索引与详情（`search_service._collectMemo`）。不这么改，卡片会把 `#xunji:doc:2:` 原样印在标题上。待办和随手记仍是纯文本，没动。

几处刻意的取舍：

- 顶栏副标固定显示日期，不再「空白时写今天、第一次自动保存后变日期」——初版实拍会莫名跳一下。
- 插入图片前若编辑器没聚焦，先把光标落到文末再插。不落位时光标停在文档开头，图会插到全文最前面（实拍确认过一次）。
- 本页没有删除按钮，删除仍在列表、详情页与回收站，跟原来一致。
- 标题留空时列表卡片用正文首行当标题；标题和正文都空时退出不落记录（沿用原来的口径）。

测试：新增 `test/memo_diary_editor_test.dart` 四组——新格式往返后纯文本不变、标题取首行；老纯文本日记不用迁移；图片块不进纯文本但日记不算空；页面挂的是 `NoteEditor` 而不是 `TextField`（整页只有一个 TextField，就是标题那一行）。全量 509 → 513 项。

体积 76,484,208 B（+65,536，回到 1.1.4+13 首版那个数，Quill 本来就在包里）。

**已知边界**：备份恢复里 `backup_service._rewriteTreePaths` 只重写认知树 `trees` 块 JSON 里的图片绝对路径，便签密文正文里的图片路径不重写。同设备恢复（应用私有目录前缀不变）没影响，跨设备恢复图文日记里的图可能打不开。这轮没改。

<a id="sec-61"></a>
## 1.1.4+13 十五轮：记录页换区间保留筛选

实机反馈的原话：「点击筛选后切换日周月筛选自动跳到全部」。以前 `_RangeTabs.onChanged` 里除了换区间还顺手 `_filter = null`，另外 `_pickDate` 换日期也清一次。理由是「换了区间，原来的筛选多半不成立」——但账目、专注、待办、文字记录这四档在周、月里同样成立，清了只会让「看本周账单」变成点两次的事。

改法：

- `_RangeTabs.onChanged` 只改 `_range`，不动 `_filter`；`_pickDate` 同理，只换 `_day`。两处注释都写清了为什么不再清。
- 补一条兜底：`showFilter` 是「区间里有记录才给五个图标」，所以整段区间全空时筛选条根本不显示。这时若还让 `_filter` 生效，用户会看到「这一周没有账单记录」却找不到取消的按钮，只能靠翻日期或换区间解套。所以 `activeFilter` 在 `snap.entries.isEmpty` 时一律按「全部」算，显示这一段自己的空态。
- 测试加「换区间不丢筛选：周/月切换后仍停在选中的那一档」：筛账目 → 切本周 → 切本月，两处都断言「食堂午饭」在、「交作业」不在，最后点「全部」才回到整段时间线。

端上复核（深色、11/17 那天）：筛「账单」后今日时间线只剩餐饮 -¥188.74 与工资 +¥140.30；切本周仍是账单（只列 11/16 与 11/17 的账目），切本月仍是账单，切回今日仍是账单。

同一轮的两处微调（用户实拍点名，都只动 `_PeriodTimeline` 一带）：

- 日期行两端贴卡片外轮廓：`_DayHeader` 原来右侧留 14、左边跟列表的 16 走（条数压着卡内金额的右边缘）。中间先试过「整条右移 3」的版本（`fromLTRB(3, 0, 11, 0)`），实拍后用户要求干脆两端对齐卡沿，于是把 `Padding` 整个去掉：ListView 的 16 左右边距就是卡片外轮廓，日期左端落在左沿、`n 条`右端落在右沿。实测 1080 宽下卡片 48–1031，日期首个字形像素 57（字体左侧留白）、条数末个字形 1029，都在字形天然留白内。
- 日期行与卡片的间距 4 → 8（`_DayHeader` 后那个 `SizedBox`）。4 时日期几乎贴在卡顶上，看着像卡片的标题栏；8 让日期独立成行，卡仍是一整块。
- 条目行的金额改成垂直居中：`_TimelineRow` 的 `Row` 从 `CrossAxisAlignment.start` 改成 `center`，金额那个 `Padding` 去掉 `top: 1`。文字块是两行（标题 + 时间/分类），右侧只有一个数字，顶对齐时右半边「上窄下宽」，金额看着像浮在行上方；居中后图标、文字块、金额三者按整行中线排。
- 删掉时间线下面那行「2026 年 · 已记录 N 天」：`_YearLink` 组件整块删（含 `today_year_review` key），`TodayPage` 的 `showYearCard` 参数一并清掉（`home_page.dart`、`day_review_page.dart` 的 `showYearCard: false` 传参同删），`today_page.dart` 里 `year_review_page.dart` 与 `review_models`/`review_service` 三个 import 随之变无用也删了。理由：时间线底下挂一行灰字，实拍像页面没写完的尾巴；年度回顾在「我的」页背面已有入口，不缺这一条路。测试同步：`review_test` 里「今日页有年视图入口」那条用例删掉，`today_checkin_refresh_test` 的锚点从年卡文案改成 `today_empty` / `today_summary_records`，全量 510 → 509 项。

<a id="sec-62"></a>
## 1.1.4+12 十四轮补充：GitHub 图标与官网端口

- 「项目开源」那行原来配的是 `Icons.code`（一个尖括号），和「源码仓库」这件事对不上。现在换 GitHub 的猫头：新增依赖 `font_awesome_flutter: ^11.0.0`，取 `FontAwesomeIcons.github`。Font Awesome 的字形不是正方形，塞进 Material `Icon` 的方形盒子里会被裁边，所以 `_AboutTile` 多了一条通路——`icon`（`IconData`）与 `brand`（`FaIconData`）二选一，后者用 `FaIcon` 渲染，构造里 `assert` 住「两个不能都不给」。代价是打包时多了品牌字体：APK 从 76,112,063 B 涨到 76,484,208 B（+372,145 B，约 0.36MB）。
- 官网地址补端口 82：`http://39.106.159.23:82`，界面上显示 `39.106.159.23:82`。原来只补了 `//`、没补端口，跳过去走的是 80，服务端直接 403——用户自己复现后给的端口号。端上点「官网」在 Chrome 里打开了寻烬工作室首页（黑橙那版），不再是 403 空白页。
- 验证：`flutter analyze` 干净、全量 509 项通过；端上「项目开源」行的猫头在同一套 36×36 方块底里显示正常，深浅色都跟 `onSurfaceVariant` 走。
- 正面再收一版（用户实拍：三行文字挤在一起、整体不好看）。根因是卡太矮——108 时三行文案占卡高 54%，上下各只剩 11；参考图里那块只占 40%，四周全是空气。改法不是缩字，是把卡抬起来：`_faceHeight` 108 → 122，行距名称→副标题 4 → 7、副标题→版本行 2 → 4（差一档，让名称独立成块、下面两行读成一组说明），名称 19 → 20，字标 50 → 54（字号 20 → 21、圆角 17），字标与文字块间距 14 → 16，版本行 11.5 → 10.5 拉开与副标题的层级。背面跟着改成垂直居中（原来是贴顶贴底），年份与三列之间给 12；空态那行提示仍带 4 的间距，122 的内容区 94 正好容得下三行（73 + 4 + 13 = 90）。
<a id="sec-63"></a>
## 1.1.4+11 十三轮：「关于」块改成卡片，「关于我们」页

- 用户给了两张参考图（图一是列表式「关于」块，图二是「关于我们」整页），四条拍板：原来那三行纯文本（版本 / 存储 / 性质）直接删掉、不搬进关于页；「检查更新」「项目开源」这轮只占位、点了没反应；支持与社区按默认做（官网、邮件可点，QQ 群点了复制群号）；备案号只显示「暂未备案」，不做跳转；页脚加一行版权。硬约束不变——「外观与主题」「数据与迁移」两块一行没动。
- 「关于」块换成 `_AboutTile`：36×36 图标底（`surfaceContainerHighest`、圆角 10）+ 标题 14 w600 + 一句灰说明 11 + 右侧 `chevron_right_rounded`（「项目开源」那行换 `open_in_new` 外链图标）。`onTap` 为空时 `InkWell` 不响应，也不出水波——挂个水波却什么都不发生，比不能点更糟。原来的 `_InfoRow` 整个删掉。
- 文案收到 `lib/app_info.dart`（`kAppName` / `kAppTagline` / `kVersionLabel` / `kBadgeLabel`），顶部双面卡和关于页共用一份，改版本号只改这里和 `pubspec.yaml` 两处。
- 关于页（`lib/pages/about_page.dart`）：顶栏用的是全站的 `ModuleTopBar`（返回箭头在左、标题左对齐），没照参考图二做居中标题——这是同一个 App 里的一页，不为了贴近参考图插一次性顶栏。主体从上到下：72×72 字标（圆角 20、`primaryContainer` 底 + 「寻」字）、名称 22 w700、版本胶囊（`surfaceContainerHighest`、圆角 999）、`关于`块（用户协议 / 隐私政策 / 备案号 值「暂未备案」）、`支持与社区`块（官网 / 发送邮件 / QQ 群，值右对齐 + 箭头）、页脚 `Copyright © 2026 寻烬工具箱`（11 号 `outline` 色居中）。颜色全走 `colorScheme`，不用 `palette`。
- 参考图二里的应用说明段落、关于大模型、联系我们、第三方开源组件都没放：用户没点名要，就不自作主张加。
- 链接复用已有的原生通道 `LinkService.openUrl`（`MethodChannel` → `ACTION_VIEW + Uri.parse`），没为这页再引 `url_launcher`；`mailto:` 走同一条通道也通。官网常量补成 `http://39.106.159.23:82`（用户原文写的是 `http:39.106.159.23`，少了斜杠、也漏了端口；不带端口走 80 会被服务端回 403），界面上显示 `39.106.159.23:82`。`openUrl` 返回 false 时弹 2 秒 `SnackBar`，兜住「这台设备没有能打开网页 / 收发邮件的应用」；QQ 群 `Clipboard.setData` 后弹「QQ 群号已复制」。
- 图标只挑标准 Material 基础集（`info_outline` / `refresh` / `code` / `open_in_new` / `chevron_right_rounded`），避开上一轮 `_rounded` 变体在端上缺字形那个坑。
- 测试：排布用例里关于块的断言换成三个模块 + 「更新检查稍后接入」+「源码地址待补」，并断言「版本」「只存在这台手机，没有云同步」已经不存在；新增「『关于我们』能进关于页，页内两块与联系方式齐全」——页内「关于我们」用 `find.descendant` 限定只算一处，页脚在屏外先 `scrollUntilVisible`，最后点 `module_back` 回到「我的」。8 项通过，全量 509 项通过。
- 验证：`dart format` / `flutter analyze` 干净；APK 76,112,059 B、SHA-256 `779F27FA98792FA00982F30A2BC8DA5C3B54FB533E96B338F1A6433C009842E9`。端上浅色与深色两套都过了一遍：关于块三行图标无缺字形、卡片与「数据与迁移」两张同宽同圆角；关于页两块齐全、页脚居中；点 QQ 群出现「QQ 群号已复制」；点「发送邮件」拉起模拟器自带 Gmail 首启页、点「官网」拉起 Chrome——通道有效，兜底文案没在端上触发过。
- 没做：检查更新的实体逻辑与项目开源的仓库地址、用户协议与隐私政策正文、备案号；「项目开源」的外链图标 15 号比上面两行 chevron 20 号小，实拍上略显不一致，这轮先留着。
<a id="sec-64"></a>
## 1.1.4+10 十二轮：「我的」页顶部卡做成双面

- 用户给的参考图是一张圆头像名片（名称 + PRO 徽章 + 副标题 + 版本行），要的是：这页顶部平时显示名片，点一下翻成今年的统计，再点翻回来。硬约束不变——「外观与主题」「数据与迁移」两块一行没动。
- 结构：新增 `_FlipCard`，两面共用同一个位置。`AnimationController` 360ms + `Curves.easeInOutCubic`；`Matrix4.identity()..setEntry(3, 2, 0.0012)..rotateY(t * pi)` 绕垂直轴翻，0.0012 是卡片翻转的常用透视量；转过后半程内容本来就是反的，再套一层 `rotateY(pi)` 把字正回来；`t` 过 0.5 才换面，中间靠 90° 处的透视自然过渡。按下 `AnimatedScale(0.985, 120ms)`，`Semantics(button: true)` 报「名片与今年的回顾，点一下互相翻面」。
- 正面 `_MeCard`：`_AppMark`（52×52、圆角 14、`primaryContainer` 底 + 「寻」字；还没有美术图标资源，等有图把这一处换成 `Image.asset` 就行）+ 「寻烬工具箱」20 号 w700 + `_Badge('自用试用版')`（`surfaceContainerHighest` 底、1px `outlineVariant` 边）+ 副标题「一天一条，长成自己的个人认知树」+ 底行左侧 `1.1.4 · build 10`、右侧「点一下翻到今年」。
- 背面 `_GlanceFace` 就是上一轮那张摘要卡（从 `_YearGlance.build` 抽出来）：年份 + 「年度回顾 ›」+ 三列（有记录 天 / 记录 条 / 打卡 次）+ 分隔线 + 一行统计口径。数字从 24 降到 22、标签 11、说明 10.5，分隔线改成上下 8 的 1px `Container`，整体比原来矮十来个 dp——翻转不该让下面的内容长跳一截。
- 两面不再等高：去掉固定 158 的 `SizedBox`，改按内容自然高度（正面约 110、背面约 128，随字号缩放），外层 `AnimatedSize(360ms, alignment: topCenter)` 让高度跟着翻转一起补间。最初那版固定 158，正面中部空出一大片，这条是看了实拍才改的。
- 切 tab 复位：`IndexedStack` 三页常驻，翻过面切走再切回来会停在背面。`MinePage` 加 `active` 参数，`main_page.dart` 传 `_index == _mineIndex`（新增常量 `_mineIndex = 2`），`_FlipCard.didUpdateWidget` 里 `_flip.value = 0` 直接归位，不播「倒着翻回去」的动画。
- 两个坑：`Icons.flip_rounded` 在端上渲染成一个方块（字形缺失），删掉图标，文案改成「点一下翻到今年」纯文字；无界高度的 `Column` 里放 `Spacer` 会出错，两面都改 `mainAxisSize: MainAxisSize.min` 加固定间距（正面 13、背面 9）。
- 测试：`test/mine_page_test.dart` 排布用例改成三段——正面（名称 / 徽章 / 副标题 / 版本行，且此时「年度回顾」不存在）、`tap('寻烬工具箱')` 翻面后（年份 / 三列 / 说明）、再点回正面；「年度回顾」用例改成先翻面再点入口（内层 `InkWell` 在手势竞技场里优先于整卡，点击不会误翻）。
- 验证：`dart format` / `flutter analyze` 干净、`test/mine_page_test.dart` 7 项、全量 508 项通过；APK 76,111,859 B、SHA-256 `EEDCDBFBAA76ACBF1080D4AA0B3A630A68E12F5E6563AE1E7ABEC3290C2F6F65`。端上深色与浅色两面都过了一遍：正面无空白、无缺字形，背面三列与说明不溢出；切到「主页」再回「我的」停在正面；翻转中间帧（约 60°）透视正常、文字不镜像、卡片不被裁。
- 没做：真实通知开关（打卡 / 专注结束 / 倒计时）仍未接进本页，密码保险箱、哈希校验这些工具入口仍在首页；年度卡片的长图形态没动。

<a id="sec-65"></a>
## 1.1.4+9 十一轮：重做「我的」页

- 先照着页读了三处问题，改动只落在「外观与主题」「数据与迁移」之外，那两块一行没动：
  - 「通知与同步」三个开关（通知提醒 / 后台同步 / 仅在 Wi-Fi 下同步）只是本地 `setState`，不落盘、重启归零；纯本地 App 里后台同步、Wi-Fi 限制本身也没有可执行的东西——整块撤掉，不留死开关。
  - 这页原先没有「我」：只有设置，看不到记录了多少天、多少条、打卡几次，也看不到版本与数据存在哪。
  - 视觉语言与其它页不是一套：18 圆角大盘卡 + primary 彩色小标题 + 圆形图标底，同屏三四处在抢眼。
- 新增年度摘要卡（`_YearGlance`）：`SearchService.ensureLoaded()` 之后调 `ReviewService.year(DateTime.now().year)`，取「有记录天数 / 记录条数 / 打卡次数」三列；加载中显示 `—` 而不是 0，避免冷启动把空数据当成真数据。右上「年度回顾 ›」直接 `push YearReviewPage(initialYear:)`，与年视图同一套口径（端上年视图抬头同样是 14 天 / 18 条）。数字 24 号 w700、`FontFeature.tabularFigures()` 等宽，单位与数字基线对齐，0 值降为次要色。卡底一行小字交代统计口径：有数据是「按本机记录统计，不含未来日期」，空数据是「今年还没有记录，从今天开始记一条」。
- 新增「关于」块（`_InfoRow` 三行）：版本 / 存储 / 性质。版本写成常量 `_versionLabel = '1.1.4 · build 9'`，与 `pubspec.yaml` 的 `version:` 是同一件事，刻意不引 `package_info_plus`（为一行字加一个插件不划算），出包时两处一起改。
- 视觉收口：
  - 首屏只留一处强调色：小标题「外观与主题 / 数据与迁移 / 关于」保持原样（属于既有外观块），「年度回顾」从 primary 改中性（文字 `onSurface` + chevron `onSurfaceVariant`）；摘要卡与关于卡的分隔线从 `outline` 换 `outlineVariant`，淡一档。
  - 摘要卡、关于卡内边距 14，其余块仍是 12：`_Card` 加了可选 `padding`（默认 12），外观块与数据块的调用一行没改，观感不变。
  - 三列标签「有记录 / 记录 / 打卡」，配「14 天 / 18 条 / 12 次」；单位 11 号灰色，与数字间距 4。
- 测试：`test/mine_page_test.dart` 排布用例按新结构重写（标题只在页面内出现一次、当年摘要、外观三档、七个色板、数据与迁移两个入口、关于三行；并断言 `通知提醒` / `后台同步` / `Switch` / `应用这套配色` 都不存在），另加「摘要里的『年度回顾』能进年视图」（push 后断言 `YearReviewPage`）。ListView 屏外的内容先 `scrollUntilVisible` 到该块最后一行（`自用试用版，未上架`），否则懒构建的后续行仍不出现。
- 验证：`dart format` / `flutter analyze`（No issues found）/ `test/mine_page_test.dart` 7 项全过；APK 76,111,859 B、SHA-256 `9272715D0C6FC53086DA2E15875598CBDAA2694ABDDBF664EDFB67A13707572F`。端上光暗两套：摘要卡 14 天 / 18 条 / 12 次与年视图抬头一致，点「年度回顾」进 2026 年视图，返回后页面状态保留；关于块滚到底完整露出，不被底栏遮挡。
- 没做：真实通知开关（打卡 / 专注结束 / 倒计时提醒）要动通知链路与持久化，本轮没接；密码保险箱、哈希校验这些工具入口仍在首页，没有搬进本页。
<a id="sec-66"></a>
## 1.1.4+8 十轮：概览四格等高

- 用户反馈「感觉条目、待办完成的卡片比专注和结余更大」。`uiautomator dump` 量了真实边界：宽四格都是 444px，高度是 244 / 244 / 244 / 241——偏小的其实是「结余」那一格，左列两格一起撑高，看上去就是左大右小。
- 根因有两层，都在 `_SummaryMetric` 的详情行：
  - 结余的详情不是纯 `Text`，而是 `FittedBox(BoxFit.scaleDown)`：`收 ¥240.30 · 支 ¥195.24` 一行放不下时整块等比缩小，高度跟着缩，比旁边固定两行的 `Text` 矮约 6dp（≈18px）。
  - 两排 `Row` 用的是 `CrossAxisAlignment.start`，同一排两格各按内容高度，谁也不对齐谁。
- 修法：
  - 详情行钉成固定高度的槽——`detailLineHeight = MediaQuery.textScalerOf(context).scale(11.5) * 1.25`，`SizedBox(height: detailLineHeight) + Align(centerLeft)` 包住 `detailWidget` 或 `Text`，`maxLines` 从 2 收到 1（现有详情都是单行短句）。缩放只影响宽度，不再影响高度；字号放大时槽也跟着长，不会被裁。
  - 两排 `Row` 外面各套一层 `IntrinsicHeight`，交叉轴改 `stretch`：同一排两格一定等高，未来换文案也不会再错位。没走「整卡 `IntrinsicHeight`」是因为两排中间有 10 的缝隙，按排各自对齐更省测量。
- 验证：`dart format` 1 变更、`flutter analyze` 无问题、`test/search_test.dart` 25 项通过；APK 76,111,855 B、SHA-256 `96085C7A…`。端上复测四格 bounds 从 `244 / 244 / 244 / 241` 变成 `244 / 244 / 244 / 244`，裁开放大看上下两排底边都齐。

<a id="sec-67"></a>
## 1.1.4+7 九轮：版本号递增 + 空档位指引 + 年度卡片成图

- **版本号回到递增节奏。** 前六版一直是 `1.1.4+6`、同名不同内容，只靠 SHA 区分，装到手机上分不清谁是谁。本轮 `pubspec.yaml` 提到 `1.1.4+7`（`versionCode` 7），之后每次出包都往上加一位，文件名带 build 号，桌面只留最近三份，旧的移进 `归档` 子目录而不再堆在一起。这一步落到 `tool/package_apk.ps1`：读 `pubspec.yaml` 的版本行 → 复制到桌面并命名 `寻烬工具箱-<版本>-build<build号>-试用版.apk` → 打印体积与 SHA-256 → 把最近三份之外的 `*-试用版*.apk` 移进 `归档`。只复制与移动，不删文件；先加 `-DryRun` 可只看不动。
- **空档位补一行指引。** 筛到「账单 / 专注 / 待办 / 记录」某一档而这一档当天（或当周、当月）确实没有内容时，空态除了「这一天没有账单记录」再补一行 11.5 号的淡字：`工时、打卡等不在这一档，点「全部」才看得到`。此前只写「没有记录」，用户容易以为数据丢了——尤其「记录」档只收文字类，工时、打卡、体重、倒计时这些本来就不在这一档。`_EmptyToday` 新增可选 `note`，只有筛到非「全部」档位时才传，`key: today_empty_note`。
- **年度卡片成图（`lib/review/year_card_page.dart`）。**
  - 入口放在年视图列表最底部（`year_card_entry`），只在当年有记录时才出现。
  - 卡片固定深色（`#161616 → #0A0A0A` 渐变 + 1px `#262626` 描边），**不跟随应用主题**：换肤不应该换掉已经发出去的那张图。逻辑宽 340、圆角 20，`RepaintBoundary` + `toImage(pixelRatio: 3)` 出约 1020 像素宽的 PNG。
  - 内容：年份大字 + 「N 天在记录 · 共 M 条」；四格微卡（条目 / 专注 / 结余 / 打卡，结余按正负取绿或红）；12 个月柱状条（高度按当月记录量相对归一，空月压到 3px 细线）；分隔线下面按「有值才出现」排工作 / 笔记 / 健身 / 错题；页脚「记录你走过的每一天」。
  - 两个出口：`保存图片` 走既有的 `saveToDownloads`（落到系统下载目录，toast 回显「已保存到 下载/寻烬工具箱-年度回顾-2026.png」）；`分享` 走 `shareFile(mime: image/png)` 拉起系统分享面板。**不改原生代码、不加插件** —— 只在 `TransferService` 补了一个 `writeCacheBytes`（写 bytes 到 `cache/exports/`），复用 build30 起就在的 `com.example.studyapp/transfer` 通道。
  - 时长与金额的格式化提到 `review_models.dart` 顶层（`reviewDuration` / `reviewMoney`），年视图与卡片共用一份，避免两处口径漂移。
- 验证：`flutter analyze` 干净；`test/review_test.dart` 新增「时长与金额格式化口径统一」「年视图底部能进年度卡片」（含 `保存图片` / `分享` 两个按钮断言），`test/search_test.dart` 空档位用例新增 `today_empty_note` 断言；全量 507 项通过。APK 76,095,475 B、SHA-256 `50527B5E…`。端上复验：记录页本月点「专注」出空态两行（第二行即指引）、年视图滚到底进卡片、点分享拉起系统面板并预览出图、点保存图片落到 `/sdcard/Download/寻烬工具箱-年度回顾-2026.png`（90,198 B）。

<a id="sec-68"></a>
## 已知差异与后续

- 引用与标题在 Quill 里互斥：给 H1 段落点「引用」会把标题属性顶掉（Redmi 也是二选一），存盘时只留其中一个；
- 树文件一次只搬一棵树；导入一律「作为一棵新树」，不提供合并进现有树（合并会牵扯同层重名与顺序，未做）；
- 导出图片不压缩（纯 Dart 只能出 PNG，出不了 JPEG），只报体积并设 25MB 上限；真要更小只能另引原生编码，暂不做；
- 导出文件先落 `cache/exports/`，系统清理缓存时会被回收（分享出去的那份不受影响）；
- 在句子中间插图片时，图片会落在光标处、把这一句拆成「前半行 + 图片 + 后半行」，不会自动另起一段（是否改成「图片永远独占一段」待确认）；
- 「记录」页自 1.1.0+2 起支持「今日 / 本周 / 本月」三档，仍是只读汇总与流水，不是可编辑的日记归档；「我的」页在 build35 增加了「数据与迁移」入口，其余仍是外观与主题配色（与原生版一致）；
- 换肤扩散只覆盖 Flutter 内容区，系统状态栏不受影响（与原生版同一限制）；
- 主题只有浅 / 深两态，未点过按钮时跟随系统，点过一次后固定为选中态；
- 原生 Java 工程仍保留在 `StudyApp` 目录，未删除，便于对照；
- 包名仍是占位 `com.example.studyapp`，release 签名用的是 Flutter 默认的 debug keystore，上架前需要换正式签名与包名；
- 原生版的旧数据（`cognition_trees.xml`）未迁移，两套存储互不相通；
- 税务模块本版不做 Android 桌面小组件（AppWidget）、商品清单批量导入、税负率行业参考区间（后两者没有可直接落地的数据源，硬做等于编数）；
- 税务导出是 CSV 长表与纯文本，没有 xlsx 样式（工程没引 Excel 包）；CSV 与 txt 都先落 `cache/exports/`，系统清缓存会回收，已分享出去的不受影响；
- 税务历史上限 300 条，超出按时间淘汰最旧的；只在退页或手动「存入历史」时落库，不做后台定时存。
- 「工资个税（按月）」要算真实当月扣税，得手动填「截至上月累计应纳税所得额 / 已预缴」两项（App 读不到税局数据，也不应该读）；不填就等于按单月（年度首月）算，结果会比真实月份偏小。
- 按月个税里的「大病医疗」按用户填的本月金额计入，实际是年度汇算时按年扣除，这里只是近似口径；专项附加六项也是让用户自己按月填，不做「是否已婚/几孩」的问答式引导。
- 计算器里只有财税那 14 个走声明式框架，自动获得历史与收藏；贷款、工资到手、大写、折扣、利息、单位、日期七页是独立页，不存历史、不能收藏（要接的话得给七个页各加一套存储，改动面比新做工具大，尚未确认是否要做）。
- 折扣计算按单笔订单、同款商品，不叠加优惠券、不跨店、不算平台补贴；「第二件半价」按两件 1.5 件价折算，不做「第三件 0 元」「满 3 件打 7 折」这类组合促销引擎。
- 贷款手续费折年化只是「月手续费 ÷ 贷款金额 × 12」的粗算，不含违约金、保险、评估费，也不参与月供。
- 倒计时本版没做「长按图标快捷方式」与「快捷设置磁贴」：两者都要在 `main.dart` 里加路由分发，那是白名单外的已有文件，得先确认才动。
- 倒计时的提醒是原生 AlarmManager + 广播实现，未接 flutter_local_notifications；精确闹钟权限被系统关掉时自动退化成带窗口的闹钟（最晚会晚约 1 分半），提醒文案里不提示这一点。
- 桌面小组件的 1×1 曾因 `minWidth/minHeight` 写 110dp 被启动器换算成 2×2，已收到 60dp，端上尺寸标签变成 1×1；4×2 只在渲染代码层验证（与 1×1 / 2×2 共用同一套 RemoteViews），未在桌面实例化。
- 小组件快照只在 App 内新建 / 编辑 / 删除、以及整点刷新时写入，App 没打开过时小组件显示占位文案；点击只回主页，不直达某一条详情。
- 「按工作日显示」的节假日表覆盖 2001 年底到 2027 年国庆（`lunar` 包自带），超出范围的年份只排周末、不排节假日，页面与本节都写明了这一点。
- 指定目标时区（跨国航班 / 海外考试）本版没做；所有计算都按设备本地时区。
- 倒计时数据存单键 `countdown_data_v1`，上限 2000 条，超出淘汰最旧的；归档条目仍占额度。
- 导入只支持 JSON 备份，CSV 只导出不导入（CSV 无类型信息，反解容易把重复规则猜错）。
- 记账的账单导入仍只有微信 xlsx 一种 adapter，支付宝 CSV 没做（样本没到手，字段口径未核对，不先硬猜）；银行流水同理。
- 两万条以上的分账本归档工具没做：用户已接受「先不做」，`maxEntries` 已放到 2 万，超限后按时间淘汰并给提示，不做可视化归档。
- 固定支出的识别条件已经可调（统计页「固定支出 › 设置 › 识别条件 › 调整」五个滑杆：连续月数 2–6、金额波动 5%–200%、平均每月笔数 0.5–5、回看 3–24 个月、最近距今 0–6 个月，默认 3 / 10% / 2.5 / 8 / 2），但三件事仍按设计不做：① 放宽条件不会解除已手动排除的商户（取消勾选写进 `fixedHides`，永久不再自动出现）；② 「恢复默认」只重置条件，不撤销手动标记与手动排除；③ 滑杆步长固定（波动 5%、笔数 0.5 笔、两个月数项各 1），不支持输入精确数值。
- 固定支出自动识别在本机 531 笔数据下为空（数据本身不满足条件，见上文），所以「自动识别到底准不准」目前只被 25 项单元测试覆盖（含放宽 / 收紧两条），没有真实流水上的自动正样本；把波动放到 115% 仍为 0 项，是因为唯一接近的「中国电信」已被手动标记、不再走自动通道。
- 备份提醒只认手动「备份到文件 / 导出 JSON」这一次动作；用 CSV 导出、或者靠系统分享把文件发出去，都不算备份，30 天后照样提醒。备份 JSON 已带上五个识别条件键，恢复后条件一致。
- 同环比的对比窗口固定按「整段左移」算，不提供「同比上一年的同一区间」这种自定义口径；年视图比的是去年同长度窗口（去年没有数据时显「新增」）。
- 分类规则记忆（build28）只学支出：收入、红包、转账、空备注都不记规则；规则也不分账本（分类本身是全局一套，规则跟着全局走）。命中时先精确、再「包含且长度差 ≤3」的容差，所以「XX 超市」这种同名不同址的商户可能被并到一条规则上。
- 规则只在两个地方生效：导入账单（新 draft 优先按规则分，预览里报「按记住的规则分好 N 笔」）与手动点「按规则重分 N 笔」。改规则、删规则都不会自动回改历史流水，新建手动记账也不走规则（手动记账本来就要自己选分类）。
- 按规则重分不可撤销（没有撤销栈），面板上带确认弹窗；条数只算当前账本，与批量改分类的口径一致。
- 全局搜索的索引只存在内存里：每次进页面按现有 store 重建，不落盘，也没有增量索引；认知树的图片块不 OCR，计算器的参数历史也不是文本内容，这两类都搜不到。
- 搜索结果自 1.1.0+2 起直接落到条目，不再先弹只读详情；只有条目 id 缺失时才回落到模块首页。要改内容仍以对应模块的编辑页为准。
- 记录页已支持今日 / 本周 / 本月三档；仍不是真正的日记归档。认知树不是 `ChangeNotifier`，树的改动不会让常驻的「记录」页即时刷新（其余六个模块会）。
- 全量备份（build35–37）只在本机导出与恢复，不做云同步、不做账号、不做口令找回；口令只存在输入的那台设备上，忘记就永久打不开。build35–37.1 恢复是整体覆盖，不支持只恢复某一个模块；build38 起可勾选恢复范围，勾选的模块整体替换、未勾选的保持本机现状。build36 起覆盖前会自动留一份「恢复前快照」，但快照同样用当次恢复口令，且只留最近 3 份。
- `.xbk` 与 build30 三模块备份、记账 JSON 备份互不兼容；旧入口仍留在各模块设置里，备份中心只认 `.xbk`。
- 选择性恢复（build38）是模块级整体替换，不做记录级合并：选中的模块内部所有键按备份整体换，同一模块里新增的记录也会被备份盖掉；想保留模块内部分新数据，目前只能先导出该模块自己的 JSON。
- 「外观设置」是第十个恢复范围，不参与九模块计数，默认随「全选」一起选中，避免恢复数据时主题被悄悄改回备份里的旧配色；只想恢复数据模块时取消勾选外观即可。
- 恢复前自动快照始终抓当前全量数据，不按勾选裁剪；失败回滚只回滚选中键，但快照本身是全量的。
- 完成弹层里的「恢复 X 项内容」按模块数量计，不是记录条数；外观设置也计入这一项。
- 备份里的图片按整个 `note_images` / `mistake_images` 目录打包，已删除便签留下的孤儿图也会进包；导出时不做引用扫描，恢复后由模块自己的清理逻辑回收。
- 进行中的番茄 `focus_run_v1` 故意不进备份；恢复不会覆盖或清空当前正在跑的计时。
- `saveToDownloads` 只在 API 37 模拟器验证了 `MediaStore.Downloads` 分支；低于 Android 10 的直写分支代码已写但未实测。
- 备份口令最小长度 8 位只做在 UI 层，数据层仅拦空口令；导出前的「我知道忘记口令不可找回」确认勾选未做，底部红字警告已写死。
- 本机备份（build37）按份数与总容量双约束保留（默认手动 5、快照 3、上限 100 MB），可单份锁定、可全部清空；锁定项不参与自动清理但可手动删除，全部锁定时可能超限且只提示不自动清理；单份体积仍随九模块数据和图片增长。
- 自动快照只留在 `filesDir/backups`，不自动同步到 Downloads；卸载 App 会清掉全部本机留档，已另存 Downloads 的那份不受影响。
- 本机备份的「删除这份」不可撤销；删除只删应用私有目录里的那一份，不会动 Downloads 里已另存的文件。
- 同一秒重复导出 / 快照会自动加 `-2` 后缀；列表按文件内嵌的创建时间排序，不按文件名排序。
- 端上验收时用 `adb shell input text` 输口令，若在软键盘上误触空格会带上尾随空格，表现成「口令不对」；这不是 App 的校验问题，重输时不要多点键盘区域。


