<div align="center">

<img src="assets/hero.png" alt="寻烬工具箱：十二个模块 · 一个 APK · 数据不出手机" width="100%">

# 寻烬工具箱

> *「十二个模块，一个 APK，数据不出手机。」*

[![License](https://img.shields.io/badge/License-GPL--3.0-blue?style=flat-square)](LICENSE)
[![Platform](https://img.shields.io/badge/Android-7.0%2B-3DDC84?style=flat-square&logo=android&logoColor=white)](#已知边界)
[![Modules](https://img.shields.io/badge/模块-12%20个-ff6b35?style=flat-square)](#十二个模块)
[![Offline](https://img.shields.io/badge/网络权限-0%20次请求-3fb950?style=flat-square)](#数据只在手机里)
[![Size](https://img.shields.io/badge/APK-74.6%20MB-8250df?style=flat-square)](https://github.com/FreeDom-Fz/xunji-toolbox-flutter/releases/latest)
[![Version](https://img.shields.io/badge/版本-1.1.4%2B13-57606a?style=flat-square)](docs/CHANGELOG.md)

**认知树笔记 · 记账 · 打卡 · 专注 · 便签 · 工时工资 · 体重训练 · 错题本 · 倒计时 · 计算器 · 财税 · 保险箱**<br>
<sub>A fully offline 12-module Android toolbox. No account, no network, no upload.</sub>

一个纯本地、离线优先的 Android 工具箱：记账、打卡、专注、便签、错题本、财税、保险箱等十二个模块装进一个 APK，0 账号、0 联网、0 上传，数据只留在你手机上。

**[⬇ 下载 APK](https://github.com/FreeDom-Fz/xunji-toolbox-flutter/releases/latest)** · [十二个模块](#十二个模块) · [工程结构](#工程结构) · [已知边界](#已知边界)

</div>

> 📦 **安装包是 debug 签名。** `android/app/build.gradle.kts` 里 `signingConfig` 还是模板默认的 debug key，任何人拿到源码都能构建出签名一致的包。它只适合自己装或给信任的人装，**不能当防篡改的分发渠道**。要对外分发得先生成自己的 keystore。

---

## 为什么是本地

没有一个记账 App 愿意把账单留在你手机上——它们要你的数据上云，才能做推荐、做会员、做广告。

这里的取舍是反过来的：**只有一个 SQLite 和一个 `shared_preferences`**。没有账号体系，没有同步服务，没有一次网络请求。换手机靠一份加密备份文件自己搬。

代价写在下面的「已知边界」里：没有跨设备同步，没有云端找回，手机丢了就是丢了。

## 十二个模块

底栏三 Tab 是全部页面的起点：**主页 / 记录 / 我的**。模块都在前两个 Tab 的快捷入口和「更多」页里，任一模块最多两跳可达。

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

首页快捷栏与「更多」页共用同一份模块目录 `lib/pages/module_catalog.dart`：快捷栏可拖排序、可增删，没放进快捷栏的模块在「更多」页按 日常 / 工具 两组列出——所以不存在「模块被藏起来、界面上点不到」的情况。

## 快速开始

1. 从 [Releases](https://github.com/FreeDom-Fz/xunji-toolbox-flutter/releases/latest) 下载 `xunji-toolbox-1.1.4.apk`
2. 允许「安装未知来源应用」
3. 安装后直接可用，不需要注册、不需要联网

自己编译（Flutter 3.47.9 / Dart 3.13.7）：

```bash
flutter pub get
flutter build apk --release
```

| 项目 | 值 |
| --- | --- |
| 平台 | Android（只生成了 android 目录） |
| 包名 | `com.example.studyapp`（沿用原生版占位值） |
| 依赖 | `shared_preferences` / `flutter_quill` / `flutter_localizations` |
| 编译 SDK / 最低版本 | compileSdk 36 / minSdk 21 |

## 数据只在手机里

- 数据落在 `shared_preferences` 与 App 私有目录，卸载即清空
- 换机靠「我的 → 备份与迁移」导出的加密备份（`.xbk`，PBKDF2 + AES-256-GCM）
- 九模块白名单打包，恢复前自动做一次快照，恢复失败可回滚
- 全站无网络请求，没有崩溃上报，没有统计 SDK

## 工程结构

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
├── search/                       # 全局搜索 + 今日复盘（只读各模块 store）
│   ├── search_models.dart        # SearchModule / SearchDoc / TodayEntry / TodaySnapshot
│   ├── search_service.dart       # 九个模块的索引收集、分词匹配、当天汇总与时间线
│   ├── search_page.dart          # 搜索页：输入即筛、结果详情弹层、打开对应模块
│   └── today_page.dart           # 今日复盘（「记录」Tab）：2×2 汇总 + 当天流水
├── mistake/                      # 错题本（模型 / 排期 / 存储 / 图片 / 五个页面）
│   ├── models/mistake_models.dart
│   ├── engine/mistake_engine.dart
│   ├── data/mistake_store.dart
│   ├── services/                 # 原生桥、提醒同步、图片占用与清理
│   ├── widgets/mistake_image.dart
│   ├── pages/                    # 首页 / 录入 / 裁剪 / 重做 / 统计
│   └── mistake_router.dart
├── backup/                       # 全量加密备份（容器 / 快照 / 留档 / 服务 / 页面）
│   ├── backup_crypto.dart        # PBKDF2-HMAC-SHA256 + AES-256-GCM，.xbk 文件格式
│   ├── backup_snapshot.dart      # 九模块白名单、zip 草稿、解包校验、计数
│   ├── backup_store.dart         # 本机留档、保留设置、单份锁定、总容量上限、全部清空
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

## 已知边界

- **安装包是 debug 签名**，不是正式发布签名，不能当防篡改的分发渠道
- **只有 Android**，没有 iOS 端
- **没有跨设备同步**：数据只在本机，换机靠手动导出 / 导入加密备份
- **没有云端找回**：手机丢失或清除数据，本地记录不回来
- **包名仍是 `com.example.studyapp`**，沿用了原生版的占位值，上架前必须改
- **自用为主**：十二个模块的交互与字段是按一个人的使用习惯定的，没有做多用户、协作、权限

## 文档

| 文件 | 里面是什么 |
| --- | --- |
| [docs/UI-SPEC.md](docs/UI-SPEC.md) | 全局外壳：iOS 化转场与触觉、三 Tab 底栏、主页标题栏、圆形扩散换肤、种子色驱动整站配色 |
| [docs/MODULES.md](docs/MODULES.md) | 模块细节：认知树三层结构、便签页、数据格式、树导出导入、计算器、税务、记账四口径、账单导入、倒计时 |
| [docs/CHANGELOG.md](docs/CHANGELOG.md) | 开发记录：从 build29 到 1.1.4+13 共三十余轮，每轮写清「改了什么、为什么这么改、验证到哪一步」 |
| [AGENTS.md](AGENTS.md) | 本仓库的 AI 协作约定（给 agent 读的那份） |

> 查某个设计为什么这么做、踩过哪些坑，去 `docs/CHANGELOG.md` 按版本号翻——每一轮都留了验收记录。

## 许可

本项目以 **GNU General Public License v3.0** 发布，全文见 [LICENSE](LICENSE)。

- **可以**：自由使用、修改、二次开发、分发，商业使用也不额外收费。
- **必须**：把改过的代码分发出去时，同样以 GPL v3 开放完整源代码，并保留原作者署名与许可声明；分发编译好的 APK 时，要一并提供取得对应源码的方式。
- **不允许**：改完之后闭源分发——包括打包上架、塞进闭源商业 App、或者只放出二进制不给源码。

关于约束边界，说清楚以免误解：GPL v3 管的是「分发」。自己在本机跑、团队内部自用、做成不对外发布的内部服务，都不触发开源义务。若希望连「改成网络服务给别人用」也一并约束，应改用 AGPL v3——本仓库目前没有采用。

---

<div align="center">

**还做过的东西**

[校园吸烟 AI 识别](https://github.com/FreeDom-Fz/Campus-Smoking-AI-Recognition-System) · [树莓派农业监测](https://github.com/FreeDom-Fz/Raspberry-dome) · [个人博客](https://freedom-fz.github.io/personal-blog/) · [全部仓库](https://github.com/FreeDom-Fz?tab=repositories)

<sub>周玄 · 寻烬工作室 ｜ GPL-3.0</sub>

</div>
