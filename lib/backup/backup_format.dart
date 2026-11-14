/// 全量备份 manifest 的格式常量。
///
/// 加密容器自己的版本在 [BackupCrypto] 里，和这里分开：容器版本决定怎么解密，
/// manifest 版本决定解密后的数据怎么读。两者都不允许静默跳过。
const String kBackupSchema = 'xunji-full-backup';

/// 当前写出的 manifest 版本。v1 只带按中文标签计数的 `counts`；
/// v2 带按模块 id 计数的 `moduleCounts`，模块显示名改了也不会错位。
const int kBackupVersion = 2;

/// 还能读进来的最老 manifest 版本。
const int kBackupMinVersion = 1;
