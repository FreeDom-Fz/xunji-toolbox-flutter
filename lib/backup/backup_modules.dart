import '../i18n/app_language.dart';

/// 一个可独立恢复的范围。
///
/// 每个数据模块与「外观设置」各自对应若干 prefs 键；认知树与错题本还分别
/// 带 `note_images/`、`mistake_images/` 目录里的图片。恢复时只写选中范围的键与图片，
/// 未选中的范围保持本机现状。密码保险箱只进这份加密备份，不提供模块级明文导出。
class BackupModule {
  const BackupModule({
    required this.id,
    required this.label,
    required this.labelEn,
    required this.prefKeys,
    this.countKey,
    this.hint,
    this.hintEn,
    this.copyNoteImages = false,
    this.copyMistakeImages = false,
  });

  final String id;
  final String label;
  final String labelEn;
  final Set<String> prefKeys;

  /// 预览里的计数键；外观设置没有条目计数，为 null。
  final String? countKey;

  /// 没有计数时显示的说明。
  final String? hint;
  final String? hintEn;

  final bool copyNoteImages;
  final bool copyMistakeImages;

  /// [label] 与 [hint] 是数据层的稳定名，界面按当前语言取显示名。
  String get displayLabel =>
      LanguageStore.instance.isEnglish ? labelEn : label;

  String get displayHint {
    if (!LanguageStore.instance.isEnglish) return hint ?? '';
    return hintEn ?? hint ?? '';
  }

  int count(Map<String, int> counts) => countKey == null ? 0 : (counts[countKey] ?? 0);
}

const List<BackupModule> kBackupModules = <BackupModule>[
  BackupModule(
    id: 'mistake',
    label: '错题本',
    labelEn: 'Mistakes',
    prefKeys: <String>{'mistake_book_v1'},
    countKey: '错题本',
    copyMistakeImages: true,
  ),
  BackupModule(
    id: 'ledger',
    label: '账本',
    labelEn: 'Ledger',
    prefKeys: <String>{'ledger_data_v1', 'ledger_data_v1_raw'},
    countKey: '账本',
  ),
  BackupModule(
    id: 'work',
    label: '工时',
    labelEn: 'Timesheet',
    prefKeys: <String>{'work_data_v1'},
    countKey: '工时',
  ),
  BackupModule(
    id: 'focus',
    label: '专注',
    labelEn: 'Focus',
    prefKeys: <String>{'focus_data_v1'},
    countKey: '专注',
  ),
  BackupModule(
    id: 'fit',
    label: '体重训练',
    labelEn: 'Fitness',
    prefKeys: <String>{'fit_data_v1'},
    countKey: '体重训练',
  ),
  BackupModule(
    id: 'checkin',
    label: '打卡',
    labelEn: 'Check-in',
    prefKeys: <String>{'checkin_data_v1'},
    countKey: '打卡',
  ),
  BackupModule(
    id: 'memo',
    label: '便签',
    labelEn: 'Notes',
    prefKeys: <String>{'memo_enc_v1', 'memo_key_v1'},
    countKey: '便签',
  ),
  BackupModule(
    id: 'tree',
    label: '认知树',
    labelEn: 'Cognition tree',
    prefKeys: <String>{'trees', 'default_tree_id'},
    countKey: '认知树',
    copyNoteImages: true,
  ),
  BackupModule(
    id: 'countdown',
    label: '倒计时',
    labelEn: 'Countdown',
    prefKeys: <String>{'countdown_data_v1'},
    countKey: '倒计时',
  ),
  BackupModule(
    id: 'tax',
    label: '计算器',
    labelEn: 'Calculators',
    prefKeys: <String>{'tax_records_v1', 'tax_favorite_calcs_v1', 'tax_ledgers_v1', 'tax_disclaimer_ok_v1'},
    countKey: '计算器',
  ),
  BackupModule(
    id: 'vault',
    label: '密码保险箱',
    labelEn: 'Vault',
    prefKeys: <String>{'vault_data_v1'},
    countKey: '密码保险箱',
    hint: '只带密文，恢复后仍需原来的主密码',
    hintEn: 'Ciphertext only; the original master password is still needed after a restore',
  ),
  BackupModule(
    id: 'appearance',
    label: '外观设置',
    labelEn: 'Appearance',
    prefKeys: <String>{'theme_mode', 'theme_seed'},
    hint: '主题模式与种子色',
    hintEn: 'Theme mode and seed colour',
  ),
];

final Set<String> kAllBackupModuleIds = Set<String>.unmodifiable(<String>{
  for (final BackupModule module in kBackupModules) module.id,
});

BackupModule? backupModuleById(String id) {
  for (final BackupModule module in kBackupModules) {
    if (module.id == id) return module;
  }
  return null;
}

Set<String> backupPrefKeysFor(Set<String> moduleIds) {
  return <String>{
    for (final BackupModule module in kBackupModules)
      if (moduleIds.contains(module.id))
        for (final String key in module.prefKeys) key,
  };
}
