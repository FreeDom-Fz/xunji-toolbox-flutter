/// App 身份信息，几个页面共用一份，避免名字和版本号在两处漂。
///
/// [kVersionLabel] 跟 `pubspec.yaml` 的 `version:` 是同一件事，出包时两处一起改。
/// 没有为一行字引 `package_info_plus`——那要新增一个插件只为读版本号，不划算。
const String kAppName = '寻烬工具箱';
const String kAppTagline = '一天一条，长成自己的个人认知树';
const String kVersionLabel = '1.1.4 · build 11';
const String kBadgeLabel = '自用试用版';
