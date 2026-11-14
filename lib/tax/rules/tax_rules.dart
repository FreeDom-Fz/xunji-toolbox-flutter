/// 税务规则常量：全部集中在这里，界面与引擎都不硬编码税率。
///
/// 口径来源（均为官方公告原文，核对于 2026-11）：
/// 1. 财政部 税务总局公告 2026 年第 10 号（《增值税法》施行后优惠政策衔接）：
///    2026-01-01 至 2027-12-31，小规模纳税人起征点月销售额 10 万元 / 季 30 万元；
///    同期间小规模纳税人发生除「销售、出租不动产或转让土地使用权」之外的应税交易，
///    依 3% 征收率减按 1% 征收。
/// 2. 财政部 税务总局公告 2023 年第 12 号：
///    小型微利企业减按 25% 计入应纳税所得额、按 20% 税率（实际 5%），
///    以及对小规模纳税人、小型微利企业、个体工商户减半征收城建税、教育费附加、
///    地方教育附加、印花税（不含证券交易）等，均执行至 2027-12-31。
/// 3. 财政部 税务总局公告 2023 年第 30 号：全年一次性奖金单独计税延续至 2027-12-31。
/// 4. 《中华人民共和国印花税法》（2022-07-01 施行）税目税率表。
library;

/// 政策版本号：政策变动时只改这里与下面的数值，界面页脚会显示
class TaxPolicy {
  static const String version = '2026.11';
  static const String effectiveFrom = '2026-01-01';
  static const String effectiveTo = '2027-12-31';

  /// 免责声明（首次进入弹一次，设置里可回看）
  static const String disclaimer =
      '本工具的计算结果依据公开税收政策推算，仅供参考，不构成专业财税建议，'
      '也不能作为申报依据。实际应纳税额以主管税务机关的认定与核定为准。'
      '政策会调整，请以财政部、国家税务总局最新公告为准。';
}

/// 增值税
class VatRules {
  /// 一般纳税人税率档
  static const double rate13 = 0.13;
  static const double rate9 = 0.09;
  static const double rate6 = 0.06;
  static const double rate0 = 0.00;

  /// 小规模征收率
  static const double levy3 = 0.03;

  /// 3% 减按 1%（2026-01-01 至 2027-12-31）
  static const double levy3Reduced = 0.01;
  static const double levy5 = 0.05;

  /// 起征点（不含税销售额）
  static const double thresholdMonthly = 100000;
  static const double thresholdQuarterly = 300000;

  /// 销售自己使用过的固定资产：3% 减按 2%
  static const double usedFixedAsset = 0.02;
}

/// 附加税费（以实际缴纳的增值税、消费税为计税依据）
class SurtaxRules {
  /// 城市维护建设税：市区 7%、县城和镇 5%、其他 1%
  static const double cityUrban = 0.07;
  static const double cityCounty = 0.05;
  static const double cityOther = 0.01;

  static const double education = 0.03;
  static const double localEducation = 0.02;

  /// 六税两费减半（小规模纳税人 / 小型微利企业 / 个体工商户）
  static const double halfFactor = 0.5;
}

/// 企业所得税
class CitRules {
  static const double standard = 0.25;
  static const double highTech = 0.15;

  /// 小型微利企业：减按 25% 计入应纳税所得额 + 20% 税率 = 实际 5%
  static const double smallMicroInclude = 0.25;
  static const double smallMicroRate = 0.20;
  static const double smallMicroEffective = smallMicroInclude * smallMicroRate;

  /// 小型微利企业上限：年应纳税所得额 300 万元（另有从业人数、资产总额条件）
  static const double smallMicroCap = 3000000;
}

/// 个人所得税：经营所得（个体工商户 / 个人独资 / 合伙）
class BusinessIncomeRules {
  /// 年减除费用 6 万元
  static const double annualDeduction = 60000;

  /// 五级超额累进：上限、税率、速算扣除数
  static const List<List<double>> brackets = [
    [30000, 0.05, 0],
    [90000, 0.10, 1500],
    [300000, 0.20, 10500],
    [500000, 0.30, 40500],
    [double.infinity, 0.35, 65500],
  ];
}

/// 个人所得税：综合所得（工资薪金年度汇算）
class SalaryRules {
  /// 基本减除费用：5000 元/月 = 6 万元/年
  static const double basicDeduction = 60000;

  /// 七级超额累进：上限、税率、速算扣除数
  static const List<List<double>> brackets = [
    [36000, 0.03, 0],
    [144000, 0.10, 2520],
    [300000, 0.20, 16920],
    [420000, 0.25, 31920],
    [660000, 0.30, 52920],
    [960000, 0.35, 85920],
    [double.infinity, 0.45, 181920],
  ];
}

/// 全年一次性奖金单独计税：按月换算后的综合所得税率表
class BonusRules {
  static const List<List<double>> monthlyBrackets = [
    [3000, 0.03, 0],
    [12000, 0.10, 210],
    [25000, 0.20, 1410],
    [35000, 0.25, 2660],
    [55000, 0.30, 4410],
    [80000, 0.35, 7160],
    [double.infinity, 0.45, 15160],
  ];
}

/// 劳务报酬预扣预缴（年度并入综合所得汇算）
class LaborRules {
  /// 每次收入不超过 4000 元：减 800 元；超过 4000 元：减 20%
  static const double smallThreshold = 4000;
  static const double smallDeduction = 800;
  static const double largeDeductionRate = 0.20;

  /// 预扣率：上限、税率、速算扣除数
  static const List<List<double>> withholding = [
    [20000, 0.20, 0],
    [50000, 0.30, 2000],
    [double.infinity, 0.40, 7000],
  ];
}

/// 专项附加扣除（2023 年提高后的标准）
class AdditionalDeductionRules {
  static const double childEducationPerChildMonthly = 2000;
  static const double infantCarePerChildMonthly = 2000;
  static const double continuingEducationMonthly = 400;
  static const double housingLoanMonthly = 1000;
  static const double housingRentMonthlyTop = 1500;
  static const double housingRentMonthlyMid = 1100;
  static const double housingRentMonthlyLow = 800;
  static const double elderlyCareMonthlyOnlyChild = 3000;
  static const double elderlyCareMonthlyShared = 1500;
  static const double seriousIllnessAnnualCap = 80000;
}

/// 印花税税目（《印花税法》税目税率表）
class StampRules {
  /// 税目名 + 税率（按合同或凭证金额计征）
  static const List<(String, double)> items = [
    ('买卖合同（购销）', 0.0003),
    ('加工承揽合同', 0.0003),
    ('建设工程合同', 0.0003),
    ('运输合同', 0.0003),
    ('租赁合同', 0.001),
    ('仓储合同', 0.001),
    ('保管合同', 0.001),
    ('借款合同', 0.00005),
    ('财产保险合同', 0.001),
    ('产权转移书据', 0.0005),
    ('营业账簿（实收资本）', 0.00025),
  ];

  /// 证券交易印花税：1‰，不参与六税两费减半
  static const double securities = 0.001;

  /// 减免幅度：小规模纳税人 / 小微 / 个体户 减半
  static const double halfFactor = 0.5;
}
