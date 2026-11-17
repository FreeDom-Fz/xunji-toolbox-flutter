/// App 身份信息，几个页面共用一份，避免名字和版本号在两处漂。
///
/// [kVersionNumber] 与 [kBuildLabel] 跟 `pubspec.yaml` 的 `version: 1.1.4+13`
/// 是同一件事，出包时一起改：点号前的给前者，加号后的给后者。
/// 没有为一行字引 `package_info_plus`——那要新增一个插件只为读版本号，不划算。
const String kAppName = '寻烬工具箱';
const String kAppTagline = '一天一条，长成自己的个人认知树';

/// 主版本号，对应 `version:` 的点号前半段。
const String kVersionNumber = '1.1.4';

/// 构建号，对应 `version:` 的加号后半段。
const String kBuildLabel = 'Build 13';

/// 关于页版本胶囊用：`1.1.4 · Build 13`
const String kVersionLabel = '$kVersionNumber · $kBuildLabel';

/// 名片正面底行用：`应用版本：1.1.4（Build 13）`
const String kVersionLine = '应用版本：$kVersionNumber（$kBuildLabel）';

const String kBadgeLabel = '自用试用版';
