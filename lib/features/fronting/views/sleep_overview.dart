import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:prism_plurality/core/router/app_routes.dart';
import 'package:prism_plurality/domain/models/member.dart';
import 'package:prism_plurality/features/dreams/dream_journal.dart';
import 'package:prism_plurality/features/fronting/providers/sleep_providers.dart';
import 'package:prism_plurality/features/members/providers/members_providers.dart';
import 'package:prism_plurality/features/settings/views/sleep_feature_settings_screen.dart';
import 'package:prism_plurality/features/sleep_log/providers/sleep_log_providers.dart';
import 'package:prism_plurality/features/sleep_log/utils/sleep_log.dart';
import 'package:prism_plurality/features/sleep_log/views/sleep_details_sheet.dart';
import 'package:prism_plurality/features/sleep_log/views/sleep_labels.dart';
import 'package:prism_plurality/features/sleep_log/views/sleep_log_screen.dart'
    show showSleepScheduleSheet;
import 'package:prism_plurality/shared/extensions/app_localizations_extension.dart';
import 'package:prism_plurality/shared/theme/app_colors.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/member_avatar.dart';

/// The Sleep overview: a calm, scannable dashboard built only from what's
/// actually logged. Sections run from "how am I doing" down to details, and
/// pair up side by side on wide screens.
class SleepOverview extends ConsumerWidget {
  const SleepOverview({super.key, required this.onLogSleep});
  final VoidCallback onLogSleep;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nightsAsync = ref.watch(sleepNightsProvider);
    final schedule = ref.watch(sleepScheduleProvider);
    final target = schedule?.number(SleepField.targetHours)?.toDouble() ?? 8;
    final nights = nightsAsync.value ?? const <SleepNight>[];
    final now = DateTime.now();
    final last7 = [
      for (final n in nights)
        if (n.end!.isAfter(now.subtract(const Duration(days: 7)))) n,
    ];
    final prior7 = [
      for (final n in nights)
        if (n.end!.isAfter(now.subtract(const Duration(days: 14))) &&
            !n.end!.isAfter(now.subtract(const Duration(days: 7))))
          n,
    ];
    final last30 = [
      for (final n in nights)
        if (n.end!.isAfter(now.subtract(const Duration(days: 30)))) n,
    ];
    final s7 = SleepSummary.of(last7, targetHours: target);
    final sPrior = SleepSummary.of(prior7, targetHours: target);
    final lastNight = nights.firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HealthHero(summary: s7, target: target, onLogSleep: onLogSleep),
        const SizedBox(height: 12),
        _StatGrid(lastNight: lastNight, s7: s7, prior: sPrior, target: target),
        if (nights.isNotEmpty) ...[
          _SectionTitle(tr(context, 'Your nights', 'Tus noches')),
          _Pair(
            first: _NightsTimeline(nights: last7, schedule: schedule),
            second: _QualityBreakdown(nights: last30),
          ),
          if (lastNight != null) ...[
            _SectionTitle(tr(context, 'Last night', 'Anoche')),
            _Pair(
              first: _LastNightSummary(night: lastNight),
              second: _Environment(night: lastNight),
            ),
          ],
          _SectionTitle(tr(context, 'Trends & insights', 'Tendencias')),
          _Pair(
            first: _TrendBars(nights: nights, target: target),
            second: _Insights(nights: last30),
          ),
        ],
        _SectionTitle(tr(context, 'More for your sleep', 'Más para tu sueño')),
        _MoreForSleep(schedule: schedule, target: target),
      ],
    );
  }
}

// ── Helpers ───────────────────────────────────────────────────────────────

Color _sleepColor(BuildContext c) => AppColors.sleep(Theme.of(c).brightness);

String _dur(Duration d) {
  final m = d.inMinutes.abs();
  return '${m ~/ 60}h ${(m % 60).toString().padLeft(2, '0')}m';
}

String _durHours(double hours) => _dur(Duration(minutes: (hours * 60).round()));

String _time(BuildContext c, DateTime t) =>
    DateFormat.jm(c.dateLocale).format(t);

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}

/// Two cards side by side on wide screens, stacked on phones.
class _Pair extends StatelessWidget {
  const _Pair({required this.first, required this.second});
  final Widget first, second;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (box.maxWidth < 680) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [first, const SizedBox(height: 12), second],
        );
      }
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: first),
            const SizedBox(width: 12),
            Expanded(child: second),
          ],
        ),
      );
    },
  );
}

class _Card extends StatelessWidget {
  const _Card({
    required this.child,
    this.title,
    this.icon,
    this.trailing,
    this.onTap,
  });
  final Widget child;
  final String? title;
  final IconData? icon;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PrismSurface(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20, color: _sleepColor(context)),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(title!, style: theme.textTheme.titleSmall),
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

// ── Sleep health ──────────────────────────────────────────────────────────

/// A 0–100 sleep health score from the last 7 nights: how much of the goal
/// was slept, how regular bedtimes were, and how nights were rated.
({int score, String weakest})? sleepHealthScore(SleepSummary s, double target) {
  if (s.nights == 0) return null;
  final duration = (s.averageAsleep.inMinutes / 60 / target).clamp(0.0, 1.0);
  final spread = s.bedtimeSpreadMin;
  final consistency = spread == null
      ? null
      : 1 - (spread / 120).clamp(0.0, 1.0);
  final q = s.averageQuality;
  final quality = q == null ? null : ((q - 1) / 4).clamp(0.0, 1.0);
  final parts = <String, (double, double)>{
    'duration': (duration, 0.45),
    if (consistency != null) 'consistency': (consistency, 0.25),
    if (quality != null) 'quality': (quality, 0.3),
  };
  final weight = parts.values.fold(0.0, (a, p) => a + p.$2);
  final score = parts.values.fold(0.0, (a, p) => a + p.$1 * p.$2) / weight;
  final weakest = parts.entries
      .reduce((a, b) => a.value.$1 <= b.value.$1 ? a : b)
      .key;
  return (score: (score * 100).round(), weakest: weakest);
}

class _HealthHero extends StatelessWidget {
  const _HealthHero({
    required this.summary,
    required this.target,
    required this.onLogSleep,
  });
  final SleepSummary summary;
  final double target;
  final VoidCallback onLogSleep;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _sleepColor(context);
    final h = sleepHealthScore(summary, target);
    final (label, message) = switch (h) {
      null => (
        tr(context, 'Just getting started', 'Empezando'),
        tr(
          context,
          'Log a few nights and Prism will show how your sleep is going.',
          'Registra algunas noches y Prism mostrará cómo va tu sueño.',
        ),
      ),
      _ => (
        h.score >= 80
            ? tr(context, 'Great', 'Excelente')
            : h.score >= 65
            ? tr(context, 'Good', 'Bien')
            : h.score >= 45
            ? tr(context, 'Fair', 'Regular')
            : tr(context, 'Needs care', 'Necesita cuidado'),
        switch (h.weakest) {
          'duration' => tr(
            context,
            'You’re sleeping less than your ${_durHours(target)} goal. An earlier wind-down could help.',
            'Duermes menos que tu meta. Empezar antes a relajarte podría ayudar.',
          ),
          'consistency' => tr(
            context,
            'Your bedtimes vary a lot. A steadier routine usually means more restful sleep.',
            'Tus horas de dormir varían mucho. Una rutina más estable suele ayudar.',
          ),
          _ => tr(
            context,
            'You’re getting the hours; your nights could feel more restful.',
            'Duermes las horas; tus noches podrían sentirse más reparadoras.',
          ),
        },
      ),
    };
    return PrismSurface(
      padding: EdgeInsets.zero,
      child: Stack(
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: CustomPaint(painter: _NightScenePainter(color)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: 0.62,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(context, 'Sleep health', 'Salud del sueño'),
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (h != null) ...[
                    const SizedBox(height: 10),
                    Semantics(
                      label: tr(
                        context,
                        'Score ${h.score} out of 100',
                        'Puntuación ${h.score} de 100',
                      ),
                      child: Row(
                        children: [
                          for (var i = 0; i < 4; i++) ...[
                            Expanded(
                              child: Container(
                                height: 7,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(9),
                                  color: h.score > i * 25
                                      ? color.withValues(
                                          alpha: h.score >= (i + 1) * 25
                                              ? 0.9
                                              : 0.55,
                                        )
                                      : color.withValues(alpha: 0.15),
                                ),
                              ),
                            ),
                            if (i < 3) const SizedBox(width: 4),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(message, style: theme.textTheme.bodySmall),
                  if (h == null) ...[
                    const SizedBox(height: 10),
                    PrismButton(
                      label: tr(context, 'Log sleep', 'Registrar sueño'),
                      icon: AppIcons.add,
                      tone: PrismButtonTone.filled,
                      onPressed: onLogSleep,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A quiet night window with a moon and a bed, in the sleep colour. Static
/// (painted once, cached by the raster cache).
class _NightScenePainter extends CustomPainter {
  _NightScenePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final left = w * 0.64;
    final soft = Paint()..color = color.withValues(alpha: 0.10);
    final mid = Paint()..color = color.withValues(alpha: 0.18);
    final strong = Paint()..color = color.withValues(alpha: 0.32);
    // Window.
    final win = RRect.fromRectAndRadius(
      Rect.fromLTWH(left + 18, h * 0.10, w * 0.26, h * 0.46),
      const Radius.circular(10),
    );
    canvas.drawRRect(win, soft);
    canvas.drawRRect(
      win,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color.withValues(alpha: 0.25),
    );
    // Moon (a crescent).
    final mc = Offset(win.center.dx + w * 0.04, win.top + h * 0.15);
    final r = math.min(w, h) * 0.07;
    canvas.saveLayer(Rect.fromCircle(center: mc, radius: r * 1.5), Paint());
    canvas.drawCircle(mc, r, Paint()..color = color.withValues(alpha: 0.75));
    canvas.drawCircle(
      mc.translate(r * 0.45, -r * 0.25),
      r * 0.85,
      Paint()..blendMode = BlendMode.clear,
    );
    canvas.restore();
    // Stars.
    for (final (dx, dy) in [(0.2, 0.25), (0.75, 0.6), (0.4, 0.7)]) {
      canvas.drawCircle(
        Offset(win.left + win.width * dx, win.top + win.height * dy),
        1.6,
        strong,
      );
    }
    // Bed.
    final bedTop = h * 0.62;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, bedTop, w - left - 6, h * 0.30),
        const Radius.circular(12),
      ),
      mid,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left + 10, bedTop - 10, w * 0.12, h * 0.12),
        const Radius.circular(10),
      ),
      strong,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          left + w * 0.06,
          bedTop + h * 0.08,
          w - left - w * 0.06 - 6,
          h * 0.22,
        ),
        const Radius.circular(10),
      ),
      soft,
    );
  }

  @override
  bool shouldRepaint(_NightScenePainter old) => old.color != color;
}

// ── Stats ─────────────────────────────────────────────────────────────────

class _StatGrid extends StatelessWidget {
  const _StatGrid({
    required this.lastNight,
    required this.s7,
    required this.prior,
    required this.target,
  });
  final SleepNight? lastNight;
  final SleepSummary s7, prior;
  final double target;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ln = lastNight;
    final delta = s7.nights == 0 || prior.nights == 0
        ? null
        : s7.averageAsleep - prior.averageAsleep;
    final tiles = [
      _Stat(
        icon: AppIcons.navSleep,
        label: tr(context, 'Last night', 'Anoche'),
        value: ln == null ? '–' : _dur(ln.asleep),
        detail: ln == null
            ? null
            : '${_time(context, ln.start)} – ${_time(context, ln.end!)}',
      ),
      _Stat(
        icon: Icons.bar_chart_rounded,
        label: tr(context, '7-day average', 'Media de 7 días'),
        value: s7.nights == 0 ? '–' : _dur(s7.averageAsleep),
        badge: delta == null || delta.inMinutes == 0
            ? null
            : '${delta.isNegative ? '↓' : '↑'} ${delta.inMinutes.abs()}m',
        badgeGood: delta != null && !delta.isNegative,
      ),
      _Stat(
        icon: Icons.hourglass_bottom_rounded,
        label: tr(context, 'Sleep debt (7 days)', 'Deuda de sueño'),
        value: s7.nights == 0
            ? '–'
            : s7.debtHours < 0.05
            ? tr(context, 'None', 'Ninguna')
            : '−${_durHours(s7.debtHours)}',
        detail: tr(
          context,
          'vs ${_durHours(target)} a night',
          'vs ${_durHours(target)} por noche',
        ),
      ),
      _Stat(
        icon: Icons.star_rounded,
        label: tr(context, 'Average rating', 'Valoración media'),
        value: s7.averageQuality == null
            ? '–'
            : '${s7.averageQuality!.toStringAsFixed(1)} / 5',
        stars: s7.averageQuality,
      ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final cols = box.maxWidth >= 680 ? 4 : 2;
        final w = (box.maxWidth - (cols - 1) * 10) / cols;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final t in tiles)
              SizedBox(
                width: w,
                child: DefaultTextStyle.merge(
                  style: theme.textTheme.bodyMedium,
                  child: t,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.label,
    required this.value,
    this.detail,
    this.badge,
    this.badgeGood = true,
    this.stars,
  });
  final IconData icon;
  final String label, value;
  final String? detail, badge;
  final bool badgeGood;
  final double? stars;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _sleepColor(context);
    return PrismSurface(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 4),
          if (badge != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: (badgeGood ? Colors.green : Colors.orange).withValues(
                  alpha: 0.15,
                ),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(badge!, style: theme.textTheme.labelSmall),
            )
          else if (stars != null)
            Row(
              children: [
                for (var i = 1; i <= 5; i++)
                  Icon(
                    i <= stars!.round()
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    size: 16,
                    color: color,
                  ),
              ],
            )
          else
            Text(
              detail ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
        ],
      ),
    );
  }
}

// ── Nights timeline & quality ─────────────────────────────────────────────

/// Bedtime → wake bars for the last 7 nights on a 6 PM → noon axis.
class _NightsTimeline extends StatelessWidget {
  const _NightsTimeline({required this.nights, this.schedule});
  final List<SleepNight> nights;
  final TrackerRecord? schedule;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _sleepColor(context);
    final list = [...nights]..sort((a, b) => a.start.compareTo(b.start));
    // Axis in minutes from noon: 6 PM (360) to noon (1440).
    const from = 360.0, to = 1440.0;
    double x(int m) => ((m.clamp(360, 1440) - from) / (to - from));
    final bed = schedule?.integer(SleepField.bedtimeMin);
    final wake = schedule?.integer(SleepField.wakeMin);
    return _Card(
      title: tr(context, 'Last 7 nights', 'Últimas 7 noches'),
      icon: Icons.nights_stay_outlined,
      child: list.isEmpty
          ? Text(
              tr(
                context,
                'No nights this week yet.',
                'Aún no hay noches esta semana.',
              ),
              style: theme.textTheme.bodySmall,
            )
          : Column(
              children: [
                for (final n in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 40,
                          child: Text(
                            DateFormat.E(context.dateLocale).format(n.end!),
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, box) {
                              final a =
                                  x(minutesFromNoon(n.start)) * box.maxWidth;
                              final b = math.max(
                                a + 4,
                                x(minutesFromNoon(n.end!)) * box.maxWidth,
                              );
                              final q = n.quality;
                              return Semantics(
                                label:
                                    '${DateFormat.MMMEd(context.dateLocale).format(n.end!)}: ${_time(context, n.start)} – ${_time(context, n.end!)}, ${_dur(n.asleep)}',
                                child: SizedBox(
                                  height: 16,
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: color.withValues(
                                              alpha: 0.07,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (bed != null)
                                        Positioned(
                                          left:
                                              x(
                                                minutesFromNoon(
                                                  DateTime(
                                                    2000,
                                                    1,
                                                    1,
                                                    bed ~/ 60,
                                                    bed % 60,
                                                  ),
                                                ),
                                              ) *
                                              box.maxWidth,
                                          top: 0,
                                          bottom: 0,
                                          child: Container(
                                            width: 1.5,
                                            color: color.withValues(alpha: 0.4),
                                          ),
                                        ),
                                      if (wake != null)
                                        Positioned(
                                          left:
                                              x(
                                                minutesFromNoon(
                                                  DateTime(
                                                    2000,
                                                    1,
                                                    1,
                                                    wake ~/ 60,
                                                    wake % 60,
                                                  ),
                                                ),
                                              ) *
                                              box.maxWidth,
                                          top: 0,
                                          bottom: 0,
                                          child: Container(
                                            width: 1.5,
                                            color: color.withValues(alpha: 0.4),
                                          ),
                                        ),
                                      Positioned(
                                        left: a,
                                        width: b - a,
                                        top: 0,
                                        bottom: 0,
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            gradient: LinearGradient(
                                              colors: [
                                                color.withValues(
                                                  alpha: 0.55 + (q ?? 3) * 0.08,
                                                ),
                                                color.withValues(
                                                  alpha: 0.35 + (q ?? 3) * 0.08,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        SizedBox(
                          width: 64,
                          child: Text(
                            _dur(n.asleep),
                            textAlign: TextAlign.end,
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(left: 40, right: 64),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final hr in [18, 24, 6, 12])
                        Text(
                          DateFormat.j(
                            context.dateLocale,
                          ).format(DateTime(2000, 1, 1, hr % 24)),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                if (bed != null && wake != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      tr(
                        context,
                        'Lines show your planned bedtime and wake time.',
                        'Las líneas marcan tu horario planeado.',
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
    );
  }
}

/// How the last 30 nights were rated, as a ring.
class _QualityBreakdown extends StatelessWidget {
  const _QualityBreakdown({required this.nights});
  final List<SleepNight> nights;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _sleepColor(context);
    final counts = <int, int>{for (var i = 1; i <= 5; i++) i: 0};
    var unrated = 0;
    for (final n in nights) {
      final q = n.quality;
      q == null ? unrated++ : counts[q] = counts[q]! + 1;
    }
    final rated = nights.length - unrated;
    final avg = SleepSummary.of(nights).averageAsleep;
    const labels = {
      5: ('Excellent', 'Excelente'),
      4: ('Good', 'Buena'),
      3: ('Fair', 'Regular'),
      2: ('Poor', 'Mala'),
      1: ('Very poor', 'Muy mala'),
    };
    Color shade(int q) => color.withValues(alpha: 0.25 + q * 0.15);
    return _Card(
      title: tr(context, 'How nights felt (30 days)', 'Cómo fueron (30 días)'),
      icon: Icons.donut_large_rounded,
      child: rated == 0
          ? Text(
              tr(
                context,
                'Rate your nights when you wake up to see the mix here.',
                'Valora tus noches al despertar para verlas aquí.',
              ),
              style: theme.textTheme.bodySmall,
            )
          : Row(
              children: [
                SizedBox(
                  width: 116,
                  height: 116,
                  child: CustomPaint(
                    painter: _RingPainter([
                      for (var q = 5; q >= 1; q--)
                        (counts[q]!.toDouble(), shade(q)),
                    ], track: color.withValues(alpha: 0.08)),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_dur(avg), style: theme.textTheme.titleSmall),
                          Text(
                            tr(context, 'average', 'media'),
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var q = 5; q >= 1; q--)
                        if (counts[q]! > 0)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: shade(q),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    tr(context, labels[q]!.$1, labels[q]!.$2),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ),
                                Text(
                                  '${(counts[q]! * 100 / rated).round()}%',
                                  style: theme.textTheme.labelMedium,
                                ),
                              ],
                            ),
                          ),
                      if (unrated > 0)
                        Text(
                          tr(
                            context,
                            '$unrated not rated',
                            '$unrated sin valorar',
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.parts, {required this.track});
  final List<(double, Color)> parts;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.shortestSide * 0.12;
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    canvas.drawArc(
      r,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    final total = parts.fold(0.0, (a, p) => a + p.$1);
    if (total <= 0) return;
    var start = -math.pi / 2;
    for (final (v, c) in parts) {
      if (v <= 0) continue;
      final sweep = v / total * math.pi * 2;
      canvas.drawArc(
        r,
        start + 0.03,
        math.max(0.01, sweep - 0.06),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..color = c,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.parts.length != parts.length ||
      old.track != track ||
      [
        for (var i = 0; i < parts.length; i++) parts[i] != old.parts[i],
      ].any((x) => x);
}

// ── Last night ────────────────────────────────────────────────────────────

class _LastNightSummary extends StatelessWidget {
  const _LastNightSummary({required this.night});
  final SleepNight night;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inBed = night.end!.difference(night.start);
    final latency = night.log?.integer(SleepField.latencyMin);
    final wakeFeel = night.log?.integer(SleepField.wakeFeeling);
    final efficiency = inBed.inMinutes == 0
        ? null
        : (night.asleep.inMinutes * 100 / inBed.inMinutes).round();
    const feel = {
      1: ('Exhausted', 'Agotado'),
      2: ('Tired', 'Cansado'),
      3: ('Okay', 'Bien'),
      4: ('Rested', 'Descansado'),
      5: ('Refreshed', 'Renovado'),
    };
    const quality = {
      1: ('Very poor', 'Muy mala'),
      2: ('Poor', 'Mala'),
      3: ('Fair', 'Regular'),
      4: ('Good', 'Buena'),
      5: ('Excellent', 'Excelente'),
    };
    final rows = <(IconData, String, String)>[
      (
        Icons.bed_outlined,
        tr(context, 'Time in bed', 'Tiempo en cama'),
        _dur(inBed),
      ),
      if (latency != null)
        (
          Icons.hourglass_empty_rounded,
          tr(context, 'Fell asleep in', 'Tardó en dormir'),
          '${latency}m',
        ),
      (
        Icons.notifications_paused_outlined,
        tr(context, 'Awakenings', 'Despertares'),
        '${night.interruptions}',
      ),
      if (efficiency != null && latency != null)
        (
          Icons.insights_rounded,
          tr(context, 'Sleep efficiency', 'Eficiencia'),
          '$efficiency%',
        ),
      if (night.quality != null)
        (
          Icons.star_outline_rounded,
          tr(context, 'Quality', 'Calidad'),
          tr(context, quality[night.quality]!.$1, quality[night.quality]!.$2),
        ),
      if (wakeFeel != null && feel[wakeFeel] != null)
        (
          Icons.wb_twilight_rounded,
          tr(context, 'Woke up feeling', 'Al despertar'),
          tr(context, feel[wakeFeel]!.$1, feel[wakeFeel]!.$2),
        ),
    ];
    return _Card(
      title: tr(context, 'Summary', 'Resumen'),
      icon: Icons.fact_check_outlined,
      child: Column(
        children: [
          for (final (icon, label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(label, style: theme.textTheme.bodyMedium),
                  ),
                  Text(value, style: theme.textTheme.titleSmall),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Environment extends StatelessWidget {
  const _Environment({required this.night});
  final SleepNight night;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final log = night.log;
    final temp = log?.number(SleepField.temperatureC);
    final tiles = <(IconData, String, String)>[
      if (temp != null)
        (
          Icons.thermostat_rounded,
          '${temp.toStringAsFixed(temp % 1 == 0 ? 0 : 1)}°C',
          tr(context, 'Temperature', 'Temperatura'),
        ),
      if (log?.str(SleepField.lighting) case final v?)
        (
          Icons.light_mode_outlined,
          sleepOptionLabel(l10n, v),
          tr(context, 'Lighting', 'Luz'),
        ),
      if (log?.str(SleepField.noise) case final v?)
        (
          Icons.volume_up_outlined,
          sleepOptionLabel(l10n, v),
          tr(context, 'Sound', 'Sonido'),
        ),
      if (log?.integer(SleepField.comfort) case final v?)
        (Icons.bed_outlined, '$v / 5', tr(context, 'Comfort', 'Comodidad')),
      if (log?.str(SleepField.location) case final v?)
        (
          Icons.place_outlined,
          sleepOptionLabel(l10n, v),
          tr(context, 'Where', 'Dónde'),
        ),
      if (log?.str(SleepField.sharedWith) case final v?)
        (
          Icons.people_outline,
          sleepOptionLabel(l10n, v),
          tr(context, 'With', 'Con'),
        ),
    ];
    return _Card(
      title: tr(context, 'Environment', 'Entorno'),
      icon: Icons.eco_outlined,
      trailing: PrismButton(
        label: tiles.isEmpty
            ? tr(context, 'Add', 'Añadir')
            : tr(context, 'Edit', 'Editar'),
        icon: tiles.isEmpty ? AppIcons.add : Icons.edit_outlined,
        density: PrismControlDensity.compact,
        onPressed: () => showSleepDetails(context, night.session),
      ),
      child: tiles.isEmpty
          ? Text(
              tr(
                context,
                'Note the room, sounds, light and comfort to learn what helps you sleep.',
                'Anota la habitación, sonidos, luz y comodidad para saber qué te ayuda.',
              ),
              style: theme.textTheme.bodySmall,
            )
          : LayoutBuilder(
              builder: (context, box) {
                final cols = box.maxWidth >= 360 ? 3 : 2;
                final w = (box.maxWidth - (cols - 1) * 8) / cols;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (icon, value, label) in tiles)
                      Container(
                        width: w,
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _sleepColor(context).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            Icon(icon, size: 22, color: _sleepColor(context)),
                            const SizedBox(height: 4),
                            Text(
                              value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(label, style: theme.textTheme.labelSmall),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
    );
  }
}

// ── Trends & insights ─────────────────────────────────────────────────────

class _TrendBars extends StatelessWidget {
  const _TrendBars({required this.nights, required this.target});
  final List<SleepNight> nights;
  final double target;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _sleepColor(context);
    final today = DateTime.now();
    final days = [
      for (var i = 6; i >= 0; i--)
        DateTime(
          today.year,
          today.month,
          today.day,
        ).subtract(Duration(days: i)),
    ];
    // Sleep is counted on the day you woke up.
    final hours = [
      for (final d in days)
        nights
                .where(
                  (n) =>
                      n.end!.year == d.year &&
                      n.end!.month == d.month &&
                      n.end!.day == d.day,
                )
                .fold(0, (a, n) => a + n.asleep.inMinutes) /
            60,
    ];
    final maxH = math.max(
      target + 1,
      hours.fold(0.0, (a, b) => math.max(a, b)),
    );
    const chartH = 120.0;
    return _Card(
      title: tr(context, 'This week', 'Esta semana'),
      icon: Icons.show_chart_rounded,
      child: Column(
        children: [
          SizedBox(
            height: chartH,
            child: Stack(
              children: [
                // Goal line.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: chartH * target / maxH,
                  child: Container(
                    height: 1.5,
                    color: color.withValues(alpha: 0.35),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < 7; i++)
                      Expanded(
                        child: Semantics(
                          label:
                              '${DateFormat.EEEE(context.dateLocale).format(days[i])}: ${_durHours(hours[i])}',
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            child: Container(
                              height: hours[i] == 0
                                  ? 3
                                  : chartH * hours[i] / maxH,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    color.withValues(
                                      alpha: hours[i] >= target ? 0.85 : 0.6,
                                    ),
                                    color.withValues(
                                      alpha: hours[i] >= target ? 0.5 : 0.3,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        DateFormat.E(context.dateLocale).format(days[i]),
                        style: theme.textTheme.labelSmall,
                      ),
                      Text(
                        hours[i] == 0
                            ? '–'
                            : '${hours[i].floor()}h${((hours[i] % 1) * 60).round().toString().padLeft(2, '0')}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            tr(
              context,
              'Line: your ${_durHours(target)} goal',
              'Línea: tu meta de ${_durHours(target)}',
            ),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Insights extends StatelessWidget {
  const _Insights({required this.nights});
  final List<SleepNight> nights;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final overall = nights.isEmpty
        ? 0.0
        : nights.fold(0, (a, n) => a + n.asleep.inMinutes) / nights.length / 60;
    final impacts =
        [
          for (final f in factorImpacts(nights))
            if (((f.averageHours - overall) * 60).abs() >= 10) f,
        ]..sort(
          (a, b) => (b.averageHours - overall).abs().compareTo(
            (a.averageHours - overall).abs(),
          ),
        );
    return _Card(
      title: tr(context, 'What seems to help', 'Lo que parece ayudar'),
      icon: Icons.auto_awesome_outlined,
      child: impacts.isEmpty
          ? Text(
              tr(
                context,
                'Add details to a few nights (caffeine, screens, lighting, noise…) and patterns will show up here.',
                'Añade detalles a algunas noches (cafeína, pantallas, luz, ruido…) y aparecerán patrones aquí.',
              ),
              style: theme.textTheme.bodySmall,
            )
          : Column(
              children: [
                for (final f in impacts.take(4))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            sleepImpactLabel(l10n, f.key),
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                        Builder(
                          builder: (context) {
                            final m = ((f.averageHours - overall) * 60).round();
                            final good = m > 0;
                            return Text(
                              '${good ? '+' : '−'}${m.abs()}m',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: good
                                    ? Colors.green.shade400
                                    : Colors.orange.shade400,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  tr(
                    context,
                    'Compared with your 30-day average. Patterns, not proof.',
                    'Comparado con tu media de 30 días. Patrones, no pruebas.',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
    );
  }
}

// ── More ──────────────────────────────────────────────────────────────────

class _MoreForSleep extends ConsumerWidget {
  const _MoreForSleep({required this.schedule, required this.target});
  final TrackerRecord? schedule;
  final double target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    final dreams = [
      for (final d
          in ref.watch(trackerKindProvider(TrackerKind.dreamEntry)).value ??
              const <TrackerRecord>[])
        if ((d.occurredAt ?? d.createdAt).isAfter(weekAgo)) d,
    ];
    final nightmares = dreams
        .where((d) => d.strings(DreamField.types).contains('nightmare'))
        .length;
    final bed = schedule?.integer(SleepField.bedtimeMin);
    final wake = schedule?.integer(SleepField.wakeMin);
    String hm(int m) => DateFormat.jm(
      context.dateLocale,
    ).format(DateTime(2000, 1, 1, m ~/ 60, m % 60));
    final morning = ref.watch(morningFrontingCountsProvider).value ?? const {};
    final members = {
      for (final m in ref.watch(allMembersProvider).value ?? const <Member>[])
        m.id: m,
    };
    final top =
        (morning.entries.where((e) => members.containsKey(e.key)).toList()
              ..sort((a, b) => b.value.compareTo(a.value)))
            .take(5)
            .toList();

    final cards = <Widget>[
      _Card(
        title: tr(context, 'Dreams', 'Sueños'),
        icon: Icons.cloud_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              dreams.isEmpty
                  ? tr(
                      context,
                      'No dreams logged this week.',
                      'Sin sueños esta semana.',
                    )
                  : tr(
                      context,
                      '${dreams.length} logged this week${nightmares > 0 ? ' · $nightmares nightmare${nightmares == 1 ? '' : 's'}' : ''}',
                      '${dreams.length} esta semana${nightmares > 0 ? ' · $nightmares pesadilla(s)' : ''}',
                    ),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                PrismButton(
                  label: tr(context, 'Dream journal', 'Diario de sueños'),
                  icon: Icons.menu_book_outlined,
                  density: PrismControlDensity.compact,
                  onPressed: () =>
                      Navigator.of(context, rootNavigator: true).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const _DreamJournalPage(),
                        ),
                      ),
                ),
                PrismButton(
                  label: tr(context, 'Log a dream', 'Anotar un sueño'),
                  icon: AppIcons.add,
                  density: PrismControlDensity.compact,
                  onPressed: () => showDreamEditor(context),
                ),
              ],
            ),
          ],
        ),
      ),
      _Card(
        title: tr(context, 'Sleep plan', 'Plan de sueño'),
        icon: Icons.event_note_outlined,
        onTap: () => showSleepScheduleSheet(context, schedule),
        trailing: Icon(AppIcons.chevronRight, size: 18),
        child: Text(
          bed == null || wake == null
              ? tr(
                  context,
                  'Set a bedtime, wake time and nightly goal.',
                  'Fija hora de dormir, de despertar y meta.',
                )
              : tr(
                  context,
                  'Bed ${hm(bed)} · Wake ${hm(wake)} · ${_durHours(target)} goal',
                  'Dormir ${hm(bed)} · Despertar ${hm(wake)} · meta ${_durHours(target)}',
                ),
          style: theme.textTheme.bodySmall,
        ),
      ),
      if (top.isNotEmpty)
        _Card(
          title: tr(context, 'Who wakes up', 'Quién despierta'),
          icon: Icons.groups_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(
                  context,
                  'Alters who most often front between 6 and 11 AM (last 60 days).',
                  'Alters que más suelen estar al frente entre 6 y 11 AM (60 días).',
                ),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  for (final e in top)
                    SizedBox(
                      width: 60,
                      child: Column(
                        children: [
                          MemberAvatar(
                            memberId: e.key,
                            avatarImageData: members[e.key]!.avatarImageData,
                            memberName: members[e.key]!.name,
                            emoji: members[e.key]!.emoji,
                            customColorEnabled:
                                members[e.key]!.customColorEnabled,
                            customColorHex: members[e.key]!.customColorHex,
                            size: 44,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            members[e.key]!.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
    ];
    final links = <(IconData, String, String, VoidCallback)>[
      (
        Icons.insights_outlined,
        tr(context, 'Analysis', 'Análisis'),
        tr(
          context,
          'Schedule, environment and what helps',
          'Horario, entorno y qué ayuda',
        ),
        () => context.push(AppRoutePaths.sleepLog),
      ),
      (
        Icons.check_circle_outline,
        tr(context, 'Habits', 'Hábitos'),
        tr(
          context,
          'Build a wind-down routine',
          'Crea una rutina para relajarte',
        ),
        () => context.go(AppRoutePaths.habits),
      ),
      (
        Icons.watch_outlined,
        tr(context, 'Integrations', 'Integraciones'),
        tr(
          context,
          'Import sleep from health apps',
          'Importa sueño de apps de salud',
        ),
        () => context.push(AppRoutePaths.integrations),
      ),
      (
        AppIcons.navSettings,
        tr(context, 'Sleep settings', 'Ajustes de sueño'),
        tr(
          context,
          'Reminders, fronting while asleep…',
          'Recordatorios, frente al dormir…',
        ),
        () => context.push(
          AppRoutePaths.settingsFeaturesSleep,
          extra: const SleepFeatureSettingsArgs(fromSleepView: true),
        ),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final cols = box.maxWidth >= 680 ? 3 : 1;
            final w = (box.maxWidth - (cols - 1) * 12) / cols;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [for (final c in cards) SizedBox(width: w, child: c)],
            );
          },
        ),
        const SizedBox(height: 12),
        PrismSurface(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (icon, title, sub, onTap) in links)
                PrismListRow(
                  leading: Icon(icon, color: _sleepColor(context)),
                  title: Text(title),
                  subtitle: Text(sub),
                  showChevron: true,
                  onTap: onTap,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DreamJournalPage extends StatelessWidget {
  const _DreamJournalPage();
  @override
  Widget build(BuildContext context) => PrismPageScaffold(
    topBar: PrismTopBar(
      title: tr(context, 'Dream journal', 'Diario de sueños'),
      showBackButton: true,
    ),
    bodyPadding: EdgeInsets.zero,
    body: const DreamJournalView(),
  );
}
