import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/features/calendar/holidays/holiday_calendar.dart';
import 'package:prism_plurality/features/calendar/holidays/world_holidays.dart';

List<String> on(int y, int m, int d) => [for (final h in worldHolidaysOn(DateTime(y, m, d))) h.id];

DateTime first(String id, int y) => worldHolidays.firstWhere((h) => h.id == id).dates(y).first;

void main() {
  test('every holiday has a unique id and works for 1990–2099', () {
    final ids = worldHolidays.map((h) => h.id).toList();
    expect(ids.toSet().length, ids.length);
    expect(worldHolidays.length, greaterThan(200));
    for (var y = 1990; y <= 2099; y++) {
      for (final h in worldHolidays) {
        for (final d in h.dates(y)) {
          expect(d.year, y, reason: '${h.id} $y');
        }
      }
    }
    // Every region and kind is represented.
    for (final r in HolidayRegion.values) {
      expect(worldHolidays.where((h) => h.region == r), isNotEmpty, reason: r.name);
    }
    for (final k in HolidayKind.values) {
      expect(worldHolidays.where((h) => h.kind == k), isNotEmpty, reason: k.name);
    }
  });

  test('the Hebrew calendar matches published dates', () {
    expect(roshHashanah(2024), DateTime(2024, 10, 3));
    expect(roshHashanah(2025), DateTime(2025, 9, 23));
    expect(roshHashanah(2026), DateTime(2026, 9, 12));
    expect(passover(2024), DateTime(2024, 4, 23));
    expect(passover(2025), DateTime(2025, 4, 13));
    expect(passover(2026), DateTime(2026, 4, 2));
    expect(hanukkah(2024), DateTime(2024, 12, 26));
    expect(hanukkah(2025), DateTime(2025, 12, 15));
    expect(first('yom_kippur', 2024), DateTime(2024, 10, 12));
    expect(first('purim', 2025), DateTime(2025, 3, 14));
    expect(first('shavuot', 2025), DateTime(2025, 6, 2));
    expect(first('tu_bishvat', 2024), DateTime(2024, 1, 25));
    expect(first('tu_bishvat', 2025), DateTime(2025, 2, 13));
    expect(first('israel_independence', 2024), DateTime(2024, 5, 14), reason: 'moved off a Monday');
    expect(first('israel_independence', 2025), DateTime(2025, 5, 1), reason: 'moved off a Saturday');
  });

  test('Easter, Orthodox Easter and the feasts around them', () {
    expect(first('easter', 2025), DateTime(2025, 4, 20));
    expect(first('easter', 2026), DateTime(2026, 4, 5));
    expect(first('orthodox_easter', 2024), DateTime(2024, 5, 5));
    expect(first('orthodox_easter', 2026), DateTime(2026, 4, 12));
    expect(first('carnival', 2026), DateTime(2026, 2, 17));
    expect(first('pentecost', 2026), DateTime(2026, 5, 24));
    expect(first('sham_el_nessim', 2026), DateTime(2026, 4, 13));
    expect(first('advent', 2026), DateTime(2026, 11, 29));
  });

  test('Islamic dates are within a day of the announced ones', () {
    void near(String id, DateTime announced) {
      final d = worldHolidays.firstWhere((h) => h.id == id).dates(announced.year).firstWhere(
        (x) => x.difference(announced).inDays.abs() <= 1,
        orElse: () => DateTime(0),
      );
      expect(d.year, announced.year, reason: '$id near $announced');
    }

    near('ramadan', DateTime(2024, 3, 11));
    near('eid_al_fitr', DateTime(2024, 4, 10));
    near('eid_al_adha', DateTime(2024, 6, 16));
    near('ramadan', DateTime(2025, 3, 1));
    near('eid_al_fitr', DateTime(2025, 3, 30));
    near('eid_al_adha', DateTime(2025, 6, 6));
    near('eid_al_fitr', DateTime(2026, 3, 20));
    near('eid_al_adha', DateTime(2026, 5, 27));
    near('islamic_new_year', DateTime(2025, 6, 26));
    expect(worldHolidays.firstWhere((h) => h.id == 'eid_al_adha').approximate, isTrue);
  });

  test('a year can hold two of the same Islamic holiday', () {
    final r = worldHolidays.firstWhere((h) => h.id == 'ramadan').dates(2030);
    expect(r, hasLength(2));
  });

  test('countries and days across the world', () {
    expect(on(2026, 1, 26), containsAll(['in_republic', 'australia_day']));
    expect(on(2026, 2, 17), containsAll(['lunar_new_year', 'carnival']));
    expect(on(2026, 3, 3), contains('lantern_festival'));
    expect(on(2026, 4, 27), containsAll(['za_freedom', 'nl_kings_day']));
    expect(on(2025, 4, 26), contains('nl_kings_day'), reason: "King's Day moves to the 26th when the 27th is a Sunday");
    expect(on(2026, 6, 19), containsAll(['midsummer', 'juneteenth', 'dragon_boat']));
    expect(on(2026, 7, 14), contains('fr_bastille'));
    expect(on(2026, 9, 25), containsAll(['mid_autumn', 'chuseok']));
    expect(on(2026, 11, 26), contains('us_thanksgiving'));
    expect(on(2026, 5, 18), contains('ca_victoria'));
    expect(on(2026, 3, 20), containsAll(['nowruz', 'jp_vernal_equinox', 'eid_al_fitr']));
    expect(on(2026, 12, 25), contains('christmas'));
    expect(worldHolidaysOn(DateTime(2026, 12, 26)).map((h) => h.id), ['boxing_day', 'kwanzaa']); expect(worldHolidaysOn(DateTime(2026, 12, 26)).first.kind, HolidayKind.public, reason: 'public holidays first');
  });

  test('settings: on by default, filters by kind and region, saved', () async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final s = c.read(holidaySettingsProvider);
    expect(s.enabled, isTrue);
    final day = DateTime(2026, 7, 14);
    expect(shownHolidaysOn(s, day).map((h) => h.id), contains('fr_bastille'));
    await c.read(holidaySettingsProvider.notifier).set(s.copyWith(hiddenRegions: {HolidayRegion.europe}));
    expect(shownHolidaysOn(c.read(holidaySettingsProvider), day).map((h) => h.id), isNot(contains('fr_bastille')));
    final saved = HolidaySettings.fromJson(jsonDecode((await SharedPreferences.getInstance()).getString('calendar_holidays_v1')!) as Map<String, Object?>);
    expect(saved.hiddenRegions, {HolidayRegion.europe});
    expect(shownHolidaysOn(const HolidaySettings(hiddenKinds: {HolidayKind.religious}), DateTime(2026, 12, 25)).map((h) => h.id), isNot(contains('christmas')));
    expect(shownHolidaysOn(const HolidaySettings(enabled: false), DateTime(2026, 12, 25)), isEmpty);
  });

  testWidgets('the day panel lists the day\'s holidays', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(home: Scaffold(body: CalendarHolidaysForDay(day: DateTime(2026, 3, 20)))),
      ),
    );
    await tester.pump();
    expect(find.text('Eid al-Fitr'), findsOneWidget);
    expect(find.text('Nowruz (Persian New Year)'), findsOneWidget);
    expect(find.textContaining('may be a day off'), findsWidgets);
  });
}
