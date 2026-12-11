import 'dart:math' as math;

import 'package:intl/intl.dart';

import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/cycle/cx/cx_catalog.dart';
import 'package:prism_plurality/features/cycle/cx/cx_data.dart';
import 'package:prism_plurality/features/cycle/utils/cycle_advanced.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/shared/ui_kit.dart';

bool cxEs(BuildContext c) => Localizations.localeOf(c).languageCode == 'es';
String cxL(BuildContext c, CxLabel l) => cxEs(c) ? l.$2 : l.$1;
String cxLang(BuildContext c) => cxEs(c) ? 'es' : 'en';

/// The user's words for period / cycle (Settings → Words).
String cxPeriodWord(BuildContext c, CxSettings s) => s.periodWord(tr(c, 'period', 'periodo'));
String cxCycleWord(BuildContext c, CxSettings s) => s.cycleWord(tr(c, 'cycle', 'ciclo'));
String cxCap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Phase colour: what the user chose, else a colour from the active theme
/// (never a fixed pink/blue/green), so it follows custom and per-alter themes.
Color cxPhaseColor(BuildContext context, CyclePhase p, CxSettings s) {
  final chosen = s.phaseColor(p.key);
  if (chosen != null) return Color(chosen);
  if (p.record != null) return Color(p.color);
  final c = Theme.of(context).colorScheme;
  return switch (p.key) {
    'menstrual' => c.primary,
    'follicular' => c.tertiary,
    'ovulation' => c.secondary,
    'luteal' => Color.lerp(c.primary, c.onSurface, 0.45)!,
    _ => c.outline,
  };
}

/// Flow shade from the theme accent: lighter for less, full for heavy.
Color cxFlowColor(BuildContext context, int flow) {
  final p = Theme.of(context).colorScheme.primary;
  return switch (flow) {
    1 => p.withValues(alpha: 0.25),
    2 => p.withValues(alpha: 0.5),
    3 => p.withValues(alpha: 0.75),
    >= 4 => p,
    _ => Colors.transparent,
  };
}

String cxFlowLabel(BuildContext c, int flow) => switch (flow) {
  1 => tr(c, 'Spotting', 'Manchado'),
  2 => tr(c, 'Light', 'Ligero'),
  3 => tr(c, 'Medium', 'Medio'),
  4 => tr(c, 'Heavy', 'Abundante'),
  _ => tr(c, 'No bleeding', 'Sin sangrado'),
};

String cxConfidenceLabel(BuildContext c, CxConfidence k) => switch (k) {
  CxConfidence.high => tr(c, 'Higher confidence', 'Confianza alta'),
  CxConfidence.medium => tr(c, 'Medium confidence', 'Confianza media'),
  CxConfidence.low => tr(c, 'Low confidence', 'Confianza baja'),
  CxConfidence.none => tr(c, 'Not enough data', 'Datos insuficientes'),
};

String cxReasonText(BuildContext c, CxReason r, CxSettings s) {
  final cyc = cxCycleWord(c, s), per = cxPeriodWord(c, s);
  return switch (r) {
    CxReason.fewCycles => tr(
      c,
      'Based on fewer than three completed ${cyc}s, so the range is wide.',
      'Basado en menos de tres ${cyc}s completos, así que el rango es amplio.',
    ),
    CxReason.irregular => tr(
      c,
      'Your recorded ${cyc}s vary quite a bit in length.',
      'Tus ${cyc}s registrados varían bastante de duración.',
    ),
    CxReason.recentChange => tr(
      c,
      'Your last two ${cyc}s were different from earlier ones, so recent ${cyc}s count more.',
      'Tus dos últimos ${cyc}s fueron distintos a los anteriores, así que cuentan más.',
    ),
    CxReason.ongoingPeriod => tr(
      c,
      'You’re logging bleeding now; the $per length is still being recorded.',
      'Estás registrando sangrado; la duración del $per aún se está registrando.',
    ),
    CxReason.late => tr(
      c,
      'The earlier estimate has passed without a new $per logged. Estimates move forward until you log one.',
      'La estimación anterior pasó sin registrar un nuevo $per. Las estimaciones avanzan hasta que registres uno.',
    ),
    CxReason.generic => tr(
      c,
      'Estimates update as you log, and can change with stress, illness, medication and more. They are not contraception and not a diagnosis.',
      'Las estimaciones cambian al registrar, y con estrés, enfermedad, medicación y más. No son anticoncepción ni diagnóstico.',
    ),
  };
}

String cxRangeText(BuildContext c, DateTime a, DateTime b) {
  final f = DateFormat.MMMd(Localizations.localeOf(c).toLanguageTag());
  if (cxDay(a) == cxDay(b)) return f.format(a);
  return '${f.format(a)} – ${f.format(b)}';
}

String cxDate(BuildContext c, DateTime d, {bool year = false}) =>
    (year ? DateFormat.yMMMd : DateFormat.MMMEd)(Localizations.localeOf(c).toLanguageTag()).format(d);

Map<String, String> cxMemberNames(WidgetRef ref, {bool preferDisplay = false}) => {
  for (final m in ref.watch(allMembersProvider).value ?? const <Member>[])
    m.id: memberLabel(m, preferDisplayName: preferDisplay),
};

/// A titled section: plain heading row with an optional trailing action.
class CxSection extends StatelessWidget {
  const CxSection({super.key, required this.title, required this.child, this.trailing, this.icon});
  final String title;
  final Widget child;
  final Widget? trailing;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8, left: 2),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: t.colorScheme.primary),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(title, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                ),
                ?trailing,
              ],
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// One line in a unified summary: label left, value right.
class CxMetricRow extends StatelessWidget {
  const CxMetricRow({super.key, required this.label, required this.value, this.hint, this.icon});
  final String label;
  final String value;
  final String? hint;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: t.colorScheme.onSurfaceVariant),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: t.textTheme.bodyMedium),
                if (hint != null)
                  Text(hint!, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(value, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

/// Circular cycle progress. Phase arcs are drawn around the ring; recorded
/// days are solid and the remainder of an estimated cycle is drawn faint.
/// When the cycle runs past its usual length the ring grows rather than
/// wrapping, so a long cycle never looks "complete".
class CxCycleRing extends StatelessWidget {
  const CxCycleRing({
    super.key,
    required this.phases,
    required this.colors,
    required this.cycleDay,
    required this.length,
    required this.child,
    this.size = 200,
  });
  final List<CyclePhase> phases;
  final List<Color> colors;
  final int? cycleDay;
  final int length;
  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      label: cycleDay == null ? null : 'Day $cycleDay of about $length',
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _RingPainter(
            phases: phases,
            colors: colors,
            day: cycleDay,
            length: math.max(length, cycleDay ?? 0),
            track: c.onSurface.withValues(alpha: 0.08),
            marker: c.onSurface,
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.phases,
    required this.colors,
    required this.day,
    required this.length,
    required this.track,
    required this.marker,
  });
  final List<CyclePhase> phases;
  final List<Color> colors;
  final int? day;
  final int length;
  final Color track;
  final Color marker;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.075;
    final rect = Offset(stroke, stroke) & Size(size.width - stroke * 2, size.height - stroke * 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt
      ..color = track;
    canvas.drawArc(rect, 0, math.pi * 2, false, base);
    if (length <= 0) return;
    final per = math.pi * 2 / length;
    const gap = 0.025;
    for (var i = 0; i < phases.length; i++) {
      final p = phases[i];
      final s = (p.startDay - 1).clamp(0, length);
      final e = (i == phases.length - 1 ? length : p.endDay).clamp(0, length);
      if (e <= s) continue;
      final start = -math.pi / 2 + s * per + gap;
      final sweep = (e - s) * per - gap * 2;
      final reached = day == null ? 0 : (day! - s).clamp(0, e - s);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = colors[i].withValues(alpha: 0.28);
      canvas.drawArc(rect, start, sweep, false, paint);
      if (reached > 0) {
        canvas.drawArc(rect, start, math.min(sweep, reached * per - gap), false, paint..color = colors[i]);
      }
    }
    if (day != null) {
      final a = -math.pi / 2 + (day! - 0.5) * per;
      final r = rect.width / 2;
      final center = rect.center + Offset(math.cos(a) * r, math.sin(a) * r);
      canvas.drawCircle(center, stroke * 0.62, Paint()..color = marker);
      canvas.drawCircle(center, stroke * 0.38, Paint()..color = track.withValues(alpha: 1));
    }
  }

  @override
  bool shouldRepaint(_RingPainter o) =>
      o.day != day || o.length != length || o.colors != colors || o.phases != phases || o.track != track;
}

/// Small flow drops: 1–4 drops so flow is readable without colour.
class CxFlowDrops extends StatelessWidget {
  const CxFlowDrops({super.key, required this.flow, this.size = 10, this.color});
  final int flow;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    if (flow <= 0) return const SizedBox.shrink();
    if (flow == 1) return Icon(Icons.circle_outlined, size: size, color: c);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [for (var i = 1; i < flow; i++) Icon(Icons.water_drop, size: size, color: c)],
    );
  }
}

/// A simple bar for compare/insight rows.
class CxBar extends StatelessWidget {
  const CxBar({super.key, required this.value, this.color, this.height = 8});
  final double value;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: c.onSurface.withValues(alpha: 0.08)),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: value.clamp(0.0, 1.0),
              child: ColoredBox(color: color ?? c.primary),
            ),
          ],
        ),
      ),
    );
  }
}

/// A tappable chip row of choices (single).
class CxChoice<T> extends StatelessWidget {
  const CxChoice({super.key, required this.options, required this.value, required this.onChanged});
  final List<(T, String)> options;
  final T? value;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final o in options)
        PrismChip(label: o.$2, selected: value == o.$1, onTap: () => onChanged(value == o.$1 ? null : o.$1)),
    ],
  );
}

/// 1–5 scale as numbered chips with end labels.
class CxScale extends StatelessWidget {
  const CxScale({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.low,
    this.high,
    this.max = 5,
    this.min = 1,
  });
  final String label;
  final int? value;
  final ValueChanged<int?> onChanged;
  final String? low;
  final String? high;
  final int max;
  final int min;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: t.textTheme.labelLarge),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = min; i <= max; i++)
                PrismChip(label: '$i', selected: value == i, onTap: () => onChanged(value == i ? null : i)),
            ],
          ),
          if (low != null || high != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '$min = ${low ?? ''} · $max = ${high ?? ''}',
                style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }
}

/// A small text-style action in the accent colour, with an optional icon.
class TextButtonLike extends StatelessWidget {
  const TextButtonLike({super.key, required this.label, required this.onTap, this.icon});
  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 16, color: c), const SizedBox(width: 4)],
              Flexible(
                child: Text(label, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: c)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks for a line of text in a dialog; null when cancelled.
Future<String?> cxAsk(BuildContext context, String title, {String initial = ''}) async {
  final c = TextEditingController(text: initial);
  final ok = await PrismDialog.show<bool>(
    context: context,
    title: title,
    builder: (_) => PrismTextField(controller: c, autofocus: true),
    actions: [
      PrismButton(
        label: tr(context, 'Cancel', 'Cancelar'),
        onPressed: () => Navigator.of(context, rootNavigator: true).pop(false),
      ),
      PrismButton(
        label: tr(context, 'Save', 'Guardar'),
        tone: PrismButtonTone.filled,
        onPressed: () => Navigator.of(context, rootNavigator: true).pop(true),
      ),
    ],
  );
  final v = c.text;
  c.dispose();
  return ok == true ? v : null;
}
