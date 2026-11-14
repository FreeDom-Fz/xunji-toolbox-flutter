# 工程安全规则

本文件是硬约束，任何自动化助手或人工改动都必须遵守。2026-11-14 曾因整文件覆盖写入丢失 `lib/backup/backup_page.dart` 约 1240 行源码，且当时工程没有版本库，无法回滚。以下规则用于防止同类事故再次发生。

## 1. 版本库

- 本工程必须保持为 git 仓库。开始任何改动前先运行 `git status --short`。
- 工作区必须是干净的，或在改动前明确知道哪些未提交内容属于当前任务。
- 每完成一个可编译、测试通过的小步，立即提交；不要攒到最后一次提交。
- 发版构建通过后打标签：`build35`、`build36`、`build37` 这种格式。
- 构建产物、APK、`.xbk`、签名文件、`key.properties` 不进版本库。
- `.githooks/pre-commit` 已启用（`core.hooksPath=.githooks`）：已跟踪的 `.dart` / `.kt` 文件超过 200 行，提交时行数少于原来的 60%，直接拒绝提交。不要用 `--no-verify` 绕过；确需大删代码时先拆成小步并说明理由。

## 2. 修改文件

- 超过 200 行的文件，禁止用 `Write` 整文件覆盖。只能按唯一上下文用 `Edit` 做局部替换。
- 新增文件可以用 `Write`；已存在文件一律先 `Read` 再 `Edit`。
- 改动前先 `Read` 目标段落，确认唯一匹配；`Edit` 报「找到多处」时补充上下文，不要改用 `Write` 绕过。
- 需要大段重构时，先提交当前状态，再分多次小步修改，每步后跑分析与相关测试。
- 任何删除、移动、批量替换前，先 `git status` 确认工作区干净；路径必须绑定为绝对路径并用 `-LiteralPath`。

## 3. 验证与提交

每个功能步至少完成：

```powershell
Set-Location C:\dev\StudyAppFlutter
$env:FLUTTER_STORAGE_BASE_URL = "https://storage.flutter-io.cn"
$env:PUB_HOSTED_URL = "https://pub.flutter-io.cn"
$env:JAVA_HOME = "C:\jdk17"
$env:Path = "C:\jdk17\bin;C:\dev\flutter\bin;" + $env:Path
C:\dev\flutter\bin\dart.bat format --page-width 120 lib test
C:\dev\flutter\bin\flutter.bat analyze
C:\dev\flutter\bin\flutter.bat test
```

- `flutter analyze` 必须 0 issue；全量测试必须全过；release 构建通过后才算完成。
- 提交信息写清楚版本与范围，例如 `build37: 备份管理收口`。
- 发版后额外留一份 `git archive` 源码压缩包到工程外，防止本地仓库损坏。

## 4. 事故处理

- 发现文件被误覆盖，立刻停止继续写入，先 `git diff --stat`、`git status`、`git log --oneline`。
- 已提交内容用 `git restore --source=<commit> -- <path>` 或 `git checkout <commit> -- <path>` 恢复。
- 未提交内容不要用 `git reset --hard` 或 `git clean -fd` 清理；先复制现场，再决定。
- 恢复后重新跑 format / analyze / test，并与事故前截图或验收记录逐项比对。

## 5. 当前基线

- `build37` 是第一个进入版本库的基线，包含重建后的 `backup_page.dart` 与 build37 备份管理功能。
- build36 及更早的源码没有版本库记录，不能从 git 恢复；只能以现有 README、测试和历史截图为准。
