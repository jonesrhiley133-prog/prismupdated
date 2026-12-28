import 'dart:math' as math;

/// Paycheck tax estimates for US workers, from 2026 tables.
///
/// Sources: IRS Rev. Proc. 2025-32 (federal brackets and standard
/// deductions), SSA (Social Security wage base), Tax Foundation
/// "2026 State Income Tax Rates and Brackets" (state brackets, deductions
/// and exemptions, as of January 1, 2026), and state agencies' 2026 employee
/// rates for disability / paid-leave programs.
///
/// This annualizes one paycheck, applies the yearly rules and divides back,
/// which is close to how payroll withholding works but not exact: employers
/// use each state's own withholding tables, W-4 choices, credits and local
/// taxes we can't see. It is an estimate, and the app says so.
const taxTablesYear = 2026;

enum FilingStatus { single, married, head }

/// (rate %, applies to income over $).
typedef Bracket = (double, int);

double _onBrackets(double income, List<Bracket> brackets) {
  var tax = 0.0;
  for (var i = 0; i < brackets.length; i++) {
    final (rate, over) = brackets[i];
    if (income <= over) break;
    final top = i + 1 < brackets.length ? math.min(income, brackets[i + 1].$2.toDouble()) : income;
    tax += (top - over) * rate / 100;
  }
  return tax;
}

// ── Federal ─────────────────────────────────────────────────────────────────

const _fedRates = [10.0, 12.0, 22.0, 24.0, 32.0, 35.0, 37.0];
const _fedOver = {
  FilingStatus.single: [0, 12400, 50400, 105700, 201775, 256225, 640600],
  FilingStatus.married: [0, 24800, 100800, 211400, 403550, 512450, 768700],
  FilingStatus.head: [0, 17700, 67450, 105700, 201750, 256200, 640600],
};
const fedStandardDeduction = {
  FilingStatus.single: 16100,
  FilingStatus.married: 32200,
  FilingStatus.head: 24150,
};
const childTaxCredit = 2200;
const socialSecurityRate = 6.2;
const socialSecurityWageBase = 184500;
const medicareRate = 1.45;
const additionalMedicareRate = 0.9;
const additionalMedicareOver = 200000;

double federalIncomeTax(double annualWages, FilingStatus s, {int children = 0}) {
  final taxable = math.max(0.0, annualWages - fedStandardDeduction[s]!);
  final over = _fedOver[s]!;
  final tax = _onBrackets(taxable, [for (var i = 0; i < 7; i++) (_fedRates[i], over[i])]);
  return math.max(0.0, tax - children * childTaxCredit);
}

// ── States ──────────────────────────────────────────────────────────────────

/// Employee-paid state disability / paid family leave premiums.
class StatePayrollTax {
  const StatePayrollTax(this.name, this.pct, {this.wageBase, this.yearlyMax});
  final String name;
  final double pct;

  /// Only wages up to this much a year are charged.
  final int? wageBase;

  /// Or the yearly charge is capped at this.
  final double? yearlyMax;

  double annual(double wages) {
    final w = wageBase == null ? wages : math.min(wages, wageBase!.toDouble());
    final t = w * pct / 100;
    return yearlyMax == null ? t : math.min(t, yearlyMax!);
  }
}

class StateTax {
  const StateTax(
    this.code,
    this.name, {
    this.single = const [],
    List<Bracket>? married,
    this.stdSingle = 0,
    this.stdMarried = 0,
    this.exSingle = 0,
    this.exMarried = 0,
    this.exDependent = 0,
    this.stdIsCredit = false,
    this.exIsCredit = false,
    this.dependentIsCredit = false,
    this.payroll = const [],
    this.note,
  }) : _married = married;

  final String code;
  final String name;
  final List<Bracket> single;
  final List<Bracket>? _married;
  List<Bracket> get married => _married ?? single;
  final int stdSingle;
  final int stdMarried;
  final int exSingle;
  final int exMarried;
  final int exDependent;

  /// The standard deduction / personal exemptions are credits off the tax
  /// rather than amounts off income.
  final bool stdIsCredit;
  final bool exIsCredit;
  final bool dependentIsCredit;
  final List<StatePayrollTax> payroll;
  final String? note;

  bool get taxesWages => single.isNotEmpty;

  /// Yearly state income tax on [annualWages].
  double incomeTax(double annualWages, FilingStatus s, {int dependents = 0}) {
    if (!taxesWages) return 0;
    final m = s == FilingStatus.married;
    final std = (m ? stdMarried : stdSingle).toDouble();
    final ex = (m ? exMarried : exSingle).toDouble();
    final dep = (exDependent * dependents).toDouble();
    var income = annualWages;
    var credits = 0.0;
    stdIsCredit ? credits += std : income -= std;
    exIsCredit ? credits += ex : income -= ex;
    dependentIsCredit ? credits += dep : income -= dep;
    final tax = _onBrackets(math.max(0, income), m ? married : single);
    return math.max(0, tax - credits);
  }

  double payrollTax(double annualWages) => payroll.fold(0.0, (n, p) => n + p.annual(annualWages));
}

const _flatNote = 'Flat rate.';

/// All 50 states and DC, by postal code.
const usStates = <StateTax>[
  StateTax('AL', 'Alabama', single: [(2, 0), (4, 500), (5, 3000)], married: [(2, 0), (4, 1000), (5, 6000)], stdSingle: 3000, stdMarried: 8500, exSingle: 1500, exMarried: 3000, exDependent: 1000, note: 'Some cities add a local tax.'),
  StateTax('AK', 'Alaska'),
  StateTax('AZ', 'Arizona', single: [(2.5, 0)], stdSingle: 8350, stdMarried: 16700, exDependent: 100, dependentIsCredit: true, note: _flatNote),
  StateTax('AR', 'Arkansas', single: [(2, 0), (3.9, 4600)], stdSingle: 2470, stdMarried: 4940, exSingle: 29, exMarried: 58, exDependent: 29, exIsCredit: true, dependentIsCredit: true),
  StateTax(
    'CA',
    'California',
    single: [(1, 0), (2, 11079), (4, 26264), (6, 41452), (8, 57542), (9.3, 72724), (10.3, 371479), (11.3, 445771), (12.3, 742953), (13.3, 1000000)],
    married: [(1, 0), (2, 22158), (4, 52528), (6, 82904), (8, 115084), (9.3, 145448), (10.3, 742958), (11.3, 891542), (12.3, 1000000), (13.3, 1485906)],
    stdSingle: 5540,
    stdMarried: 11080,
    exSingle: 153,
    exMarried: 306,
    exDependent: 153,
    exIsCredit: true,
    dependentIsCredit: true,
    payroll: [StatePayrollTax('State Disability Insurance (SDI)', 1.3)],
  ),
  StateTax('CO', 'Colorado', single: [(4.4, 0)], stdSingle: 16100, stdMarried: 32200, note: '$_flatNote Denver and a few cities add a small monthly tax.'),
  StateTax(
    'CT',
    'Connecticut',
    single: [(2, 0), (4.5, 10000), (5.5, 50000), (6, 100000), (6.5, 200000), (6.9, 250000), (6.99, 500000)],
    married: [(2, 0), (4.5, 20000), (5.5, 100000), (6, 200000), (6.5, 400000), (6.9, 500000), (6.99, 1000000)],
    exSingle: 15000,
    exMarried: 24000,
    payroll: [StatePayrollTax('Paid Leave', 0.5, wageBase: socialSecurityWageBase)],
  ),
  StateTax('DE', 'Delaware', single: [(2.2, 2000), (3.9, 5000), (4.8, 10000), (5.2, 20000), (5.55, 25000), (6.6, 60000)], stdSingle: 3250, stdMarried: 6500, exSingle: 110, exMarried: 220, exDependent: 110, exIsCredit: true, dependentIsCredit: true),
  StateTax('DC', 'District of Columbia', single: [(4, 0), (6, 10000), (6.5, 40000), (8.5, 60000), (9.25, 250000), (9.75, 500000), (10.75, 1000000)], stdSingle: 16100, stdMarried: 32200),
  StateTax('FL', 'Florida'),
  StateTax('GA', 'Georgia', single: [(5.19, 0)], stdSingle: 12000, stdMarried: 24000, exDependent: 4000, note: _flatNote),
  StateTax(
    'HI',
    'Hawaii',
    single: [(1.4, 0), (3.2, 9600), (5.5, 14400), (6.4, 19200), (6.8, 24000), (7.2, 36000), (7.6, 48000), (7.9, 125000), (8.25, 175000), (9, 225000), (10, 275000), (11, 325000)],
    married: [(1.4, 0), (3.2, 19200), (5.5, 28800), (6.4, 38400), (6.8, 48000), (7.2, 72000), (7.6, 96000), (7.9, 250000), (8.25, 350000), (9, 450000), (10, 550000), (11, 650000)],
    stdSingle: 4400,
    stdMarried: 8800,
    exSingle: 1144,
    exMarried: 2288,
    exDependent: 1144,
  ),
  StateTax('ID', 'Idaho', single: [(5.3, 4811)], married: [(5.3, 9622)], stdSingle: 16100, stdMarried: 32200, note: _flatNote),
  StateTax('IL', 'Illinois', single: [(4.95, 0)], exSingle: 2925, exMarried: 5850, exDependent: 2925, note: _flatNote),
  StateTax('IN', 'Indiana', single: [(2.95, 0)], exSingle: 1000, exMarried: 2000, exDependent: 1000, note: '$_flatNote Every county adds a local tax (about 1–3%).'),
  StateTax('IA', 'Iowa', single: [(3.8, 0)], stdSingle: 16100, stdMarried: 32200, exSingle: 40, exMarried: 80, exDependent: 40, exIsCredit: true, dependentIsCredit: true, note: _flatNote),
  StateTax('KS', 'Kansas', single: [(5.2, 0), (5.58, 23000)], married: [(5.2, 0), (5.58, 46000)], stdSingle: 3605, stdMarried: 8240, exSingle: 9160, exMarried: 18320, exDependent: 2320),
  StateTax('KY', 'Kentucky', single: [(3.5, 0)], stdSingle: 3360, stdMarried: 3360, note: '$_flatNote Most cities and counties add a local tax.'),
  StateTax('LA', 'Louisiana', single: [(3, 0)], stdSingle: 12875, stdMarried: 25750, note: _flatNote),
  StateTax('ME', 'Maine', single: [(5.8, 0), (6.75, 27399), (7.15, 64849)], married: [(5.8, 0), (6.75, 54849), (7.15, 129749)], stdSingle: 8350, stdMarried: 16700, exSingle: 5300, exMarried: 10600, exDependent: 305, dependentIsCredit: true),
  StateTax(
    'MD',
    'Maryland',
    single: [(2, 0), (3, 1000), (4, 2000), (4.75, 3000), (5, 100000), (5.25, 125000), (5.5, 150000), (5.75, 250000), (6.25, 500000), (6.5, 1000000)],
    married: [(2, 0), (3, 1000), (4, 2000), (4.75, 3000), (5, 150000), (5.25, 175000), (5.5, 225000), (5.75, 300000), (6.25, 600000), (6.5, 1200000)],
    stdSingle: 3350,
    stdMarried: 6700,
    exSingle: 3200,
    exMarried: 6400,
    exDependent: 3200,
    note: 'Every county adds a local tax (about 2.25–3.3%).',
  ),
  StateTax('MA', 'Massachusetts', single: [(5, 0), (9, 1083150)], exSingle: 4400, exMarried: 8800, exDependent: 1000, payroll: [StatePayrollTax('Paid Family & Medical Leave', 0.46, wageBase: socialSecurityWageBase)]),
  StateTax('MI', 'Michigan', single: [(4.25, 0)], exSingle: 5900, exMarried: 11800, exDependent: 5900, note: '$_flatNote Detroit and some cities add a local tax.'),
  StateTax('MN', 'Minnesota', single: [(5.35, 0), (6.8, 33310), (7.85, 109430), (9.85, 203150)], married: [(5.35, 0), (6.8, 48700), (7.85, 193480), (9.85, 337930)], stdSingle: 15300, stdMarried: 30600, exDependent: 5300),
  StateTax('MS', 'Mississippi', single: [(4, 10000)], stdSingle: 2300, stdMarried: 4600, exSingle: 6000, exMarried: 12000, exDependent: 1500, note: _flatNote),
  StateTax('MO', 'Missouri', single: [(2, 1348), (2.5, 2696), (3, 4044), (3.5, 5392), (4, 6740), (4.5, 8088), (4.7, 9436)], stdSingle: 16100, stdMarried: 32200, note: 'Kansas City and St. Louis add a 1% city tax.'),
  StateTax('MT', 'Montana', single: [(4.7, 0), (5.65, 47500)], married: [(4.7, 0), (5.65, 95000)], stdSingle: 16100, stdMarried: 32200),
  StateTax('NE', 'Nebraska', single: [(2.46, 0), (3.51, 4130), (4.55, 24760)], married: [(2.46, 0), (3.51, 8250), (4.55, 49530)], stdSingle: 8850, stdMarried: 17700, exSingle: 176, exMarried: 352, exDependent: 176, exIsCredit: true, dependentIsCredit: true),
  StateTax('NV', 'Nevada'),
  StateTax('NH', 'New Hampshire'),
  StateTax(
    'NJ',
    'New Jersey',
    single: [(1.4, 0), (1.75, 20000), (3.5, 35000), (5.53, 40000), (6.37, 75000), (8.97, 500000), (10.75, 1000000)],
    married: [(1.4, 0), (1.75, 20000), (2.45, 50000), (3.5, 70000), (5.53, 80000), (6.37, 150000), (8.97, 500000), (10.75, 1000000)],
    exSingle: 1000,
    exMarried: 2000,
    exDependent: 1500,
    payroll: [StatePayrollTax('Disability & Family Leave Insurance', 0.42, wageBase: 171100)],
    note: 'Newark adds a payroll tax paid by employers.',
  ),
  StateTax('NM', 'New Mexico', single: [(1.5, 0), (3.2, 5500), (4.3, 16500), (4.7, 33500), (4.9, 66500), (5.9, 210000)], married: [(1.5, 0), (3.2, 8000), (4.3, 25000), (4.7, 50000), (4.9, 100000), (5.9, 315000)], stdSingle: 16100, stdMarried: 32200, exDependent: 4000),
  StateTax(
    'NY',
    'New York',
    single: [(3.9, 0), (4.4, 8500), (5.15, 11700), (5.4, 13900), (5.9, 80650), (6.85, 215400), (9.65, 1077550), (10.3, 5000000), (10.9, 25000000)],
    married: [(3.9, 0), (4.4, 17150), (5.15, 23600), (5.4, 27900), (5.9, 161550), (6.85, 323200), (9.65, 2155350), (10.3, 5000000), (10.9, 25000000)],
    stdSingle: 8000,
    stdMarried: 16050,
    exDependent: 1000,
    payroll: [StatePayrollTax('Paid Family Leave', 0.432, yearlyMax: 411.91), StatePayrollTax('Disability (DBL)', 0.5, yearlyMax: 31.2)],
    note: 'New York City and Yonkers add their own income tax.',
  ),
  StateTax('NC', 'North Carolina', single: [(3.99, 0)], stdSingle: 12750, stdMarried: 25500, note: _flatNote),
  StateTax('ND', 'North Dakota', single: [(1.95, 48475), (2.5, 244825)], married: [(1.95, 80975), (2.5, 298075)], stdSingle: 16100, stdMarried: 32200),
  StateTax('OH', 'Ohio', single: [(2.75, 26050)], exSingle: 2400, exMarried: 4800, exDependent: 2400, note: '$_flatNote Most cities add a local tax (about 1–2.5%).'),
  StateTax('OK', 'Oklahoma', single: [(2.5, 3750), (3.5, 4900), (4.5, 7200)], married: [(2.5, 7500), (3.5, 9800), (4.5, 14400)], stdSingle: 6350, stdMarried: 12700, exSingle: 1000, exMarried: 2000, exDependent: 1000),
  StateTax(
    'OR',
    'Oregon',
    single: [(4.75, 0), (6.75, 4550), (8.75, 11400), (9.9, 125000)],
    married: [(4.75, 0), (6.75, 9100), (8.75, 22800), (9.9, 250000)],
    stdSingle: 2910,
    stdMarried: 5820,
    exSingle: 256,
    exMarried: 512,
    exDependent: 256,
    exIsCredit: true,
    dependentIsCredit: true,
    payroll: [StatePayrollTax('Paid Leave Oregon', 0.6, wageBase: socialSecurityWageBase), StatePayrollTax('Statewide transit tax', 0.1)],
    note: 'Portland-area taxes (Metro, Multnomah County) aren’t included.',
  ),
  StateTax('PA', 'Pennsylvania', single: [(3.07, 0)], note: '$_flatNote Almost every town adds a local earned income tax (often 1%; Philadelphia about 3.7%).'),
  StateTax('RI', 'Rhode Island', single: [(3.75, 0), (4.75, 82050), (5.99, 186450)], stdSingle: 11200, stdMarried: 22400, exSingle: 5250, exMarried: 10500, exDependent: 5250, payroll: [StatePayrollTax('Temporary Disability Insurance', 1.3, wageBase: 89200)]),
  StateTax('SC', 'South Carolina', single: [(0, 0), (3, 3640), (6, 18230)], stdSingle: 8350, stdMarried: 16700, exDependent: 4930),
  StateTax('SD', 'South Dakota'),
  StateTax('TN', 'Tennessee'),
  StateTax('TX', 'Texas'),
  StateTax('UT', 'Utah', single: [(4.5, 0)], stdSingle: 966, stdMarried: 1932, stdIsCredit: true, exDependent: 2111, note: _flatNote),
  StateTax('VT', 'Vermont', single: [(3.35, 0), (6.6, 49400), (7.6, 119700), (8.75, 249700)], married: [(3.35, 0), (6.6, 82500), (7.6, 199450), (8.75, 304000)], stdSingle: 7650, stdMarried: 15300, exSingle: 5300, exMarried: 10600, exDependent: 5300),
  StateTax('VA', 'Virginia', single: [(2, 0), (3, 3000), (5, 5000), (5.75, 17000)], stdSingle: 8750, stdMarried: 17500, exSingle: 930, exMarried: 1860, exDependent: 930),
  StateTax('WA', 'Washington', payroll: [StatePayrollTax('Paid Family & Medical Leave', 0.8072, wageBase: socialSecurityWageBase), StatePayrollTax('WA Cares (long-term care)', 0.58)], note: 'No income tax on wages.'),
  StateTax('WV', 'West Virginia', single: [(2.22, 0), (2.96, 10000), (3.33, 25000), (4.44, 40000), (4.82, 60000)], exSingle: 2000, exMarried: 4000, exDependent: 2000),
  StateTax('WI', 'Wisconsin', single: [(3.5, 0), (4.4, 15110), (5.3, 51950), (7.65, 332720)], married: [(3.5, 0), (4.4, 20150), (5.3, 69260), (7.65, 443630)], stdSingle: 13960, stdMarried: 25840, exSingle: 700, exMarried: 1400, exDependent: 700),
  StateTax('WY', 'Wyoming'),
];

final Map<String, StateTax> usStateByCode = {for (final s in usStates) s.code: s};

// ── Paycheck estimate ───────────────────────────────────────────────────────

/// What the user told us about their taxes (saved in Work settings).
class TaxProfile {
  const TaxProfile({
    this.state,
    this.filing = FilingStatus.single,
    this.dependents = 0,
    this.pretaxCents = 0,
    this.localPct = 0,
    this.extraCents = 0,
  });

  /// A [usStates] code; null means taxes aren't estimated.
  final String? state;
  final FilingStatus filing;

  /// Children under 17 (federal credit) / dependents (state exemptions).
  final int dependents;

  /// Per paycheck, taken out before income tax (401(k), health insurance…).
  final int pretaxCents;

  /// City or county income tax, % of gross.
  final double localPct;

  /// Extra withholding per paycheck (W-4 step 4c).
  final int extraCents;

  StateTax? get stateTax => usStateByCode[state];
}

class TaxLine {
  const TaxLine(this.label, this.cents);
  final String label;
  final int cents;
}

class PaycheckTax {
  const PaycheckTax({
    required this.grossCents,
    required this.federal,
    required this.socialSecurity,
    required this.medicare,
    required this.state,
    required this.statePayroll,
    required this.local,
    required this.extra,
    required this.pretax,
  });
  final int grossCents;
  final int federal;
  final int socialSecurity;
  final int medicare;
  final int state;
  final List<TaxLine> statePayroll;
  final int local;
  final int extra;
  final int pretax;

  int get taxCents =>
      federal + socialSecurity + medicare + state + local + extra + statePayroll.fold(0, (n, l) => n + l.cents);
  int get netCents => grossCents - taxCents - pretax;

  /// Share of gross going to taxes.
  double get rate => grossCents == 0 ? 0 : taxCents / grossCents;
}

/// How many paychecks a year a schedule gives.
double paychecksPerYear(String type, {int customDays = 14}) => switch (type) {
  'weekly' => 52,
  'semimonthly' => 24,
  'monthly' => 12,
  'custom' => 365 / math.max(1, customDays),
  _ => 26,
};

/// Taxes taken from one paycheck of [grossCents], assuming every paycheck in
/// the year is the same size.
PaycheckTax estimatePaycheckTax(int grossCents, double perYear, TaxProfile p) {
  final gross = grossCents / 100;
  final pretax = math.min(grossCents, p.pretaxCents);
  final annualGross = gross * perYear;
  final annualWages = (grossCents - pretax) / 100 * perYear;
  int per(double yearly) => (yearly / perYear * 100).round();
  final st = p.stateTax;
  return PaycheckTax(
    grossCents: grossCents,
    pretax: pretax,
    federal: per(federalIncomeTax(annualWages, p.filing, children: p.dependents)),
    socialSecurity: per(math.min(annualGross, socialSecurityWageBase.toDouble()) * socialSecurityRate / 100),
    medicare: per(
      annualGross * medicareRate / 100 +
          math.max(0, annualGross - additionalMedicareOver) * additionalMedicareRate / 100,
    ),
    state: st == null ? 0 : per(st.incomeTax(annualWages, p.filing, dependents: p.dependents)),
    statePayroll: [
      if (st != null)
        for (final t in st.payroll) TaxLine(t.name, per(t.annual(annualGross))),
    ],
    local: (grossCents * p.localPct / 100).round(),
    extra: grossCents == 0 ? 0 : p.extraCents,
  );
}
