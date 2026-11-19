/// App 身份信息，几个页面共用一份。
///
/// [kVersionNumber] 与 [kBuildLabel] 跟 `pubspec.yaml` 的 `version: 1.1.4+13`
/// 是同一件事，出包时一起改。
const String kAppName = '寻烬工具箱';
const String kAppTagline = '慢慢深耕自己，时间自会给你答案';

/// 主版本号，对应 `version:` 的点号前半段。
const String kVersionNumber = '1.1.4';

/// 构建号，对应 `version:` 的加号后半段。
const String kBuildLabel = 'Build 13';

/// 关于页版本胶囊用：`1.1.4 · Build 13`
const String kVersionLabel = '$kVersionNumber · $kBuildLabel';

const String kBadgeLabel = '自用试用版';
