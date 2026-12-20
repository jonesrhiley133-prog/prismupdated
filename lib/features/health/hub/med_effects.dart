import 'package:prism_plurality/features/insights/utils/cross_patterns.dart';

/// What is compared before and after a medication change.
enum EffectMeasure { sleep, mood, switches, dissociation, symptoms }

/// One measure in the two weeks before and after a change.
class EffectRow {
  const EffectRow(this.measure, this.before, this.after, this.beforeDays, this.afterDays);
  final EffectMeasure measure;
  final double before;
  final double after;
  final int beforeDays;
  final int afterDays;
}

/// Days of data needed on each side before a measure is shown.
const effectMinDays = 3;

DateTime _d(DateTime t) => DateTime(t.year, t.month, t.day);

/// Compares the [window] days before [at] with [at] and the days after it.
/// Only days with data count, and a measure needs [effectMinDays] on both
/// sides. This shows what changed around the same time, not why.
List<EffectRow> compareAround(Map<DateTime, PatternDay> days, DateTime at, {int window = 14}) {
  final pivot = _d(at);
  final before = <PatternDay>[], after = <PatternDay>[];
  for (final MapEntry(:key, :value) in days.entries) {
    final diff = _d(key).difference(pivot).inDays;
    if (diff < 0 && diff >= -window) before.add(value);
    if (diff >= 0 && diff < window) after.add(value);
  }
  final out = <EffectRow>[];
  void add(EffectMeasure m, double? Function(PatternDay) pick) {
    final a = [for (final d in before) ?pick(d)];
    final b = [for (final d in after) ?pick(d)];
    if (a.length < effectMinDays || b.length < effectMinDays) return;
    double avg(List<double> v) => v.reduce((x, y) => x + y) / v.length;
    out.add(EffectRow(m, avg(a), avg(b), a.length, b.length));
  }

  add(EffectMeasure.sleep, (d) => d.sleepBefore);
  add(EffectMeasure.mood, (d) => d.mood);
  add(EffectMeasure.switches, (d) => d.switches?.toDouble());
  add(EffectMeasure.dissociation, (d) => d.dissociation == null ? null : (d.dissociation! > 0 ? 1.0 : 0.0));
  add(EffectMeasure.symptoms, (d) => d.symptoms == null ? null : (d.symptoms! > 0 ? 1.0 : 0.0));
  return out;
}
