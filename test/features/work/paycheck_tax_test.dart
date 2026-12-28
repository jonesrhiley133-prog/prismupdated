import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/features/work/center/work_calc.dart';
import 'package:prism_plurality/features/work/center/work_tax.dart';

void main() {
  test('all 50 states and DC, unique codes, brackets in order', () {
    expect(usStates, hasLength(51));
    expect(usStateByCode, hasLength(51));
    for (final s in usStates) {
      for (final b in [s.single, s.married]) {
        for (var i = 1; i < b.length; i++) {
          expect(b[i].$2, greaterThan(b[i - 1].$2), reason: s.code);
        }
      }
    }
    for (final c in ['AK', 'FL', 'NV', 'NH', 'SD', 'TN', 'TX', 'WA', 'WY']) {
      expect(usStateByCode[c]!.taxesWages, isFalse, reason: c);
    }
  });

  test('federal 2026 brackets', () {
    // \$52,000 single: 35,900 taxable → 1,240 + 12% of 23,500.
    expect(federalIncomeTax(52000, FilingStatus.single), closeTo(4060, 0.01));
    expect(federalIncomeTax(52000, FilingStatus.single, children: 1), closeTo(1860, 0.01));
    expect(federalIncomeTax(16000, FilingStatus.single), 0);
    expect(federalIncomeTax(100000, FilingStatus.married), closeTo(2480 + 0.12 * (67800 - 24800), 0.01));
  });

  test('a \$2,000 paycheck every 2 weeks in California', () {
    final t = estimatePaycheckTax(200000, 26, const TaxProfile(state: 'CA'));
    expect(t.federal, 15615);
    expect(t.socialSecurity, 12400);
    expect(t.medicare, 2900);
    expect(t.state, 4498);
    expect(t.statePayroll.single.cents, 2600);
    expect(t.netCents, 200000 - 15615 - 12400 - 2900 - 4498 - 2600);
  });

  test('Texas has no state tax; pre-tax deductions lower income tax only', () {
    final tx = estimatePaycheckTax(200000, 26, const TaxProfile(state: 'TX'));
    expect(tx.state, 0);
    expect(tx.statePayroll, isEmpty);
    final k = estimatePaycheckTax(200000, 26, const TaxProfile(state: 'TX', pretaxCents: 20000));
    expect(k.federal, lessThan(tx.federal));
    expect(k.socialSecurity, tx.socialSecurity);
    expect(k.netCents, 200000 - k.taxCents - 20000);
  });

  test('Social Security stops at the wage base', () {
    final t = estimatePaycheckTax(1000000, 26, const TaxProfile(state: 'FL'));
    expect(t.socialSecurity, (184500 * 0.062 / 26 * 100).round());
    expect(t.medicare, greaterThan((1000000 * 0.0145).round()));
  });

  test('paydays every 2 weeks from the last one', () {
    final last = DateTime(2026, 12, 26);
    final p = PaySchedule(anchor: anchorForPayday(last, 14, 5), lastPaid: last);
    expect(payPeriodFor(p, DateTime(2026, 12, 20)).payday, last);
    final next = upcomingPayPeriods(p, DateTime(2026, 12, 28), 3);
    expect([for (final x in next) x.payday], [DateTime(2027, 1, 9), DateTime(2027, 1, 23), DateTime(2027, 2, 6)]);
    expect(upcomingPayPeriods(p, last, 1).single.payday, last, reason: 'payday today counts');
    expect(paychecksPerYear('biweekly'), 26);
    expect(const PaySchedule().type, 'biweekly');
  });
}
