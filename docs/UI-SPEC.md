# 全局外壳 · UI SPEC

> 从 README 拆出的外壳层设计：iOS 化转场与触觉、三 Tab 底栏、主页标题栏与圆形扩散换肤、「我的」页配色板、种子色驱动整站。
> 各模块细节见 [MODULES.md](MODULES.md)，迭代日志见 [CHANGELOG.md](CHANGELOG.md)。

---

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
