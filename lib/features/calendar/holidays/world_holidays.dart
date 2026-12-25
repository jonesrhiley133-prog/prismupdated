// Holidays from around the world, for the Calendar.
//
// Everything works offline for any year:
// - fixed dates and "nth weekday" rules;
// - Western and Orthodox Easter (and the feasts that follow them);
// - the Hebrew calendar, computed exactly (molad + postponement rules);
// - the Islamic calendar, computed arithmetically (the tabular calendar),
//   which can be a day off from the date announced after the moon is seen;
// - lunisolar holidays (Lunar New Year, Diwali, Mid-Autumn, …) from tables
//   of announced dates, so they only appear for the years listed.
library;

import 'package:prism_plurality/features/smart_notifications/holidays.dart' show easterSunday, nthWeekday;

enum HolidayKind {
  public('Public holidays', 'Días festivos', '🏛️'),
  religious('Religious', 'Religiosos', '🕯️'),
  cultural('Cultural', 'Culturales', '🎉'),
  observance('International days', 'Días internacionales', '🌐');

  const HolidayKind(this.en, this.es, this.emoji);
  final String en;
  final String es;
  final String emoji;
}

enum HolidayRegion {
  worldwide('Worldwide', 'Todo el mundo'),
  africa('Africa', 'África'),
  americas('Americas', 'América'),
  asia('Asia', 'Asia'),
  europe('Europe', 'Europa'),
  middleEast('Middle East', 'Oriente Medio'),
  oceania('Oceania', 'Oceanía');

  const HolidayRegion(this.en, this.es);
  final String en;
  final String es;
}

typedef HolidayDates = List<DateTime> Function(int year);

class WorldHoliday {
  const WorldHoliday(
    this.id,
    this.name,
    this.emoji,
    this.kind,
    this.region,
    this.where,
    this.dates, {
    this.approximate = false,
    this.note,
  });

  final String id;
  final String name;
  final String emoji;
  final HolidayKind kind;
  final HolidayRegion region;

  /// Who keeps it: a country, several, or a faith ("Japan", "Jewish").
  final String where;
  final HolidayDates dates;

  /// The date can differ by a day where you live (moon sighting, local custom).
  final bool approximate;

  /// e.g. "Begins at sundown the evening before".
  final String? note;
}

// ───────────────────────────── Date rules ─────────────────────────────

HolidayDates _fixed(int m, int d) => (y) => [DateTime(y, m, d)];
HolidayDates _nth(int m, int weekday, int n) => (y) => [nthWeekday(y, m, weekday, n)];
HolidayDates _easter(int offset) => (y) {
  final e = easterSunday(y);
  return [DateTime(e.year, e.month, e.day + offset)];
};
HolidayDates _orthodox(int offset) => (y) {
  final e = orthodoxEaster(y);
  return [DateTime(e.year, e.month, e.day + offset)];
};
HolidayDates _table(Map<int, String> t) => (y) {
  final s = t[y];
  if (s == null) return const [];
  final p = s.split('-');
  return [DateTime(y, int.parse(p[0]), int.parse(p[1]))];
};

/// The first [weekday] on or after [m]/[d].
DateTime _onOrAfter(int y, int m, int d, int weekday) {
  var x = DateTime(y, m, d);
  while (x.weekday != weekday) {
    x = DateTime(x.year, x.month, x.day + 1);
  }
  return x;
}

/// The last [weekday] on or before [m]/[d].
DateTime _onOrBefore(int y, int m, int d, int weekday) {
  var x = DateTime(y, m, d);
  while (x.weekday != weekday) {
    x = DateTime(x.year, x.month, x.day - 1);
  }
  return x;
}

DateTime _fromRd(int rd) {
  final u = DateTime.utc(1, 1, 1).add(Duration(days: rd - 1));
  return DateTime(u.year, u.month, u.day);
}

/// Orthodox (Julian-computus) Easter Sunday, as a Gregorian date (1900–2099).
DateTime orthodoxEaster(int y) {
  final a = y % 4, b = y % 7, c = y % 19;
  final d = (19 * c + 15) % 30, e = (2 * a + 4 * b - d + 34) % 7;
  final month = (d + e + 114) ~/ 31, day = ((d + e + 114) % 31) + 1;
  return DateTime(y, month, day + 13);
}

// Hebrew calendar (Calendrical Calculations): fixed day of 1 Tishrei.
int _hebrewElapsed(int y) {
  final months = (235 * y - 234) ~/ 19;
  final parts = 12084 + 13753 * months;
  var day = 29 * months + parts ~/ 25920;
  if ((3 * (day + 1)) % 7 < 3) day++;
  return day;
}

int _hebrewDelay(int y) {
  final a = _hebrewElapsed(y - 1), b = _hebrewElapsed(y), c = _hebrewElapsed(y + 1);
  if (c - b == 356) return 2;
  if (b - a == 382) return 1;
  return 0;
}

int _hebrewNewYear(int h) => -1373427 + _hebrewElapsed(h) + _hebrewDelay(h);

/// Rosh Hashanah (1 Tishrei) in Gregorian year [y].
DateTime roshHashanah(int y) => _fromRd(_hebrewNewYear(y + 3761));

/// The first day of Passover (15 Nisan) in Gregorian year [y].
DateTime passover(int y) => _fromRd(_hebrewNewYear(y + 3761) - 163);

HolidayDates _fromRoshHashanah(int days) => (y) {
  final r = roshHashanah(y);
  return [DateTime(r.year, r.month, r.day + days)];
};
HolidayDates _fromPassover(int days) => (y) {
  final p = passover(y);
  return [DateTime(p.year, p.month, p.day + days)];
};

DateTime hanukkah(int y) {
  final h = y + 3761;
  final rh = _hebrewNewYear(h);
  final length = _hebrewNewYear(h + 1) - rh;
  final cheshvan = length % 10 == 5 ? 30 : 29; // complete years: 355 / 385
  return _fromRd(rh + 30 + cheshvan + 24);
}

DateTime _tuBishvat(int y) {
  final h = y + 3760;
  final leap = _hebrewNewYear(h + 1) - _hebrewNewYear(h) > 380;
  final p = passover(y);
  return DateTime(p.year, p.month, p.day - (leap ? 89 : 59));
}

/// Yom Ha'atzmaut: 5 Iyar, moved off Friday/Saturday (to Thursday) and Monday (to Tuesday).
DateTime _israelIndependence(int y) {
  final p = passover(y);
  final d = DateTime(p.year, p.month, p.day + 20);
  final shift = switch (d.weekday) {
    DateTime.friday => -1,
    DateTime.saturday => -2,
    DateTime.monday => 1,
    _ => 0,
  };
  return DateTime(d.year, d.month, d.day + shift);
}

// Islamic tabular calendar (civil epoch, 16 July 622 Julian).
int _islamicRd(int y, int m, int d) =>
    d + 29 * (m - 1) + (6 * m - 1) ~/ 11 + (y - 1) * 354 + (3 + 11 * y) ~/ 30 + 227014;

/// Every date in Gregorian year [y] that is [d] of Islamic month [m]
/// (the Islamic year is 11 days shorter, so some years have two).
HolidayDates _islamic(int m, int d) => (y) {
  final guess = ((y - 622) * 33) ~/ 32;
  return [
    for (var h = guess - 1; h <= guess + 2; h++)
      if (_fromRd(_islamicRd(h, m, d)) case final x when x.year == y) x,
  ];
};

/// The March / September equinox day (Japan's official formula, 1980–2099).
DateTime _equinox(int y, {required bool march}) {
  final base = march ? 20.8431 : 23.2488;
  final day = (base + 0.242194 * (y - 1980) - (y - 1980) ~/ 4).floor();
  return DateTime(y, march ? 3 : 9, day);
}

const _mon = DateTime.monday, _thu = DateTime.thursday, _fri = DateTime.friday, _sun = DateTime.sunday;
const _pub = HolidayKind.public, _rel = HolidayKind.religious, _cul = HolidayKind.cultural, _obs = HolidayKind.observance;
const _world = HolidayRegion.worldwide,
    _africa = HolidayRegion.africa,
    _americas = HolidayRegion.americas,
    _asia = HolidayRegion.asia,
    _europe = HolidayRegion.europe,
    _me = HolidayRegion.middleEast,
    _oceania = HolidayRegion.oceania;

const _sundown = 'Begins at sundown the evening before';
const _moon = 'Depends on the moon being seen; may be a day off where you live';

final _lunarNewYear = _table({
  2024: '2-10',
  2025: '1-29',
  2026: '2-17',
  2027: '2-6',
  2028: '1-26',
  2029: '2-13',
  2030: '2-3',
  2031: '1-23',
  2032: '2-11',
  2033: '1-31',
  2034: '2-19',
  2035: '2-8',
});
final _midAutumn = _table({2024: '9-17', 2025: '10-6', 2026: '9-25', 2027: '9-15', 2028: '10-3'});

// ───────────────────────────── The holidays ─────────────────────────────

final List<WorldHoliday> worldHolidays = [
  // ── Worldwide ──
  WorldHoliday('new_year', "New Year's Day", '🎆', _pub, _world, 'Worldwide', _fixed(1, 1)),
  WorldHoliday('holocaust_day', 'International Holocaust Remembrance Day', '🕯️', _obs, _world, 'United Nations', _fixed(1, 27)),
  WorldHoliday('cancer_day', 'World Cancer Day', '🎗️', _obs, _world, 'International', _fixed(2, 4)),
  WorldHoliday('valentines', "Valentine's Day", '💝', _cul, _world, 'Many countries', _fixed(2, 14)),
  WorldHoliday('mother_language', 'International Mother Language Day', '🗣️', _obs, _world, 'UNESCO', _fixed(2, 21)),
  WorldHoliday('did_awareness', 'DID Awareness Day', '🌈', _obs, _world, 'International', _fixed(3, 5)),
  WorldHoliday('womens_day', "International Women's Day", '💐', _obs, _world, 'International (public holiday in some countries)', _fixed(3, 8)),
  WorldHoliday('happiness_day', 'International Day of Happiness', '😊', _obs, _world, 'United Nations', _fixed(3, 20)),
  WorldHoliday('water_day', 'World Water Day', '💧', _obs, _world, 'United Nations', _fixed(3, 22)),
  WorldHoliday('tdov', 'Trans Day of Visibility', '🏳️‍⚧️', _obs, _world, 'International', _fixed(3, 31)),
  WorldHoliday('autism_day', 'World Autism Awareness Day', '♾️', _obs, _world, 'United Nations', _fixed(4, 2)),
  WorldHoliday('health_day', 'World Health Day', '🩺', _obs, _world, 'WHO', _fixed(4, 7)),
  WorldHoliday('earth_day', 'Earth Day', '🌍', _obs, _world, 'International', _fixed(4, 22)),
  WorldHoliday('book_day', 'World Book Day', '📚', _obs, _world, 'UNESCO', _fixed(4, 23)),
  WorldHoliday('workers_day', "International Workers' Day", '✊', _pub, _world, 'Public holiday in 80+ countries', _fixed(5, 1)),
  WorldHoliday('idahobit', 'International Day Against Homophobia, Biphobia & Transphobia', '🏳️‍🌈', _obs, _world, 'International', _fixed(5, 17)),
  WorldHoliday('mothers_day', "Mother's Day", '💐', _cul, _world, 'US, Canada, Australia, Germany, Japan, Brazil & more', _nth(5, _sun, 2)),
  WorldHoliday('childrens_day', "International Children's Day", '🧒', _obs, _world, 'China, Eastern Europe & more', _fixed(6, 1)),
  WorldHoliday('environment_day', 'World Environment Day', '🌱', _obs, _world, 'United Nations', _fixed(6, 5)),
  WorldHoliday('fathers_day', "Father's Day", '👔', _cul, _world, 'US, Canada, UK, India, Japan & more', _nth(6, _sun, 3)),
  WorldHoliday('refugee_day', 'World Refugee Day', '🤝', _obs, _world, 'United Nations', _fixed(6, 20)),
  WorldHoliday('yoga_day', 'International Day of Yoga', '🧘', _obs, _world, 'United Nations', _fixed(6, 21)),
  WorldHoliday('friendship_day', 'International Day of Friendship', '🫂', _obs, _world, 'United Nations', _fixed(7, 30)),
  WorldHoliday('indigenous_day', "International Day of the World's Indigenous Peoples", '🪶', _obs, _world, 'United Nations', _fixed(8, 9)),
  WorldHoliday('youth_day', 'International Youth Day', '🧑', _obs, _world, 'United Nations', _fixed(8, 12)),
  WorldHoliday('suicide_prevention', 'World Suicide Prevention Day', '💛', _obs, _world, 'International', _fixed(9, 10)),
  WorldHoliday('peace_day', 'International Day of Peace', '🕊️', _obs, _world, 'United Nations', _fixed(9, 21)),
  WorldHoliday('teachers_day', "World Teachers' Day", '🍎', _obs, _world, 'UNESCO', _fixed(10, 5)),
  WorldHoliday('mental_health_day', 'World Mental Health Day', '💚', _obs, _world, 'WHO', _fixed(10, 10)),
  WorldHoliday('halloween', 'Halloween', '🎃', _cul, _world, 'Many countries', _fixed(10, 31)),
  WorldHoliday('kindness_day', 'World Kindness Day', '💗', _obs, _world, 'International', _fixed(11, 13)),
  WorldHoliday('childrens_day_un', "World Children's Day", '🎈', _obs, _world, 'United Nations', _fixed(11, 20)),
  WorldHoliday('tdor', 'Trans Day of Remembrance', '🕯️', _obs, _world, 'International', _fixed(11, 20)),
  WorldHoliday('aids_day', 'World AIDS Day', '🎗️', _obs, _world, 'International', _fixed(12, 1)),
  WorldHoliday('disability_day', 'International Day of Persons with Disabilities', '♿', _obs, _world, 'United Nations', _fixed(12, 3)),
  WorldHoliday('human_rights_day', 'Human Rights Day', '⚖️', _obs, _world, 'United Nations', _fixed(12, 10)),
  WorldHoliday('nye', "New Year's Eve", '🥂', _cul, _world, 'Worldwide', _fixed(12, 31)),

  // ── Christian ──
  WorldHoliday('epiphany', "Epiphany / Three Kings' Day", '👑', _rel, _world, 'Christian (public holiday in Spain, Italy, Mexico & more)', _fixed(1, 6)),
  WorldHoliday('orthodox_christmas', 'Orthodox Christmas', '✨', _rel, _world, 'Orthodox Christian (Russia, Serbia, Ethiopia, Egypt & more)', _fixed(1, 7)),
  WorldHoliday('carnival', 'Carnival / Mardi Gras', '🎭', _cul, _world, 'Brazil, Caribbean, Europe, New Orleans & more', _easter(-47)),
  WorldHoliday('ash_wednesday', 'Ash Wednesday', '✝️', _rel, _world, 'Christian', _easter(-46)),
  WorldHoliday('palm_sunday', 'Palm Sunday', '🌿', _rel, _world, 'Christian', _easter(-7)),
  WorldHoliday('maundy_thursday', 'Holy Thursday', '✝️', _rel, _world, 'Christian', _easter(-3)),
  WorldHoliday('good_friday', 'Good Friday', '✝️', _rel, _world, 'Christian (public holiday in many countries)', _easter(-2)),
  WorldHoliday('easter', 'Easter Sunday', '🐣', _rel, _world, 'Christian', _easter(0)),
  WorldHoliday('easter_monday', 'Easter Monday', '🐰', _rel, _world, 'Christian (public holiday in Europe, Australia & more)', _easter(1)),
  WorldHoliday('ascension', 'Ascension Day', '☁️', _rel, _world, 'Christian', _easter(39)),
  WorldHoliday('pentecost', 'Pentecost', '🕊️', _rel, _world, 'Christian', _easter(49)),
  WorldHoliday('whit_monday', 'Whit Monday', '🕊️', _rel, _world, 'Christian (public holiday in Germany, France & more)', _easter(50)),
  WorldHoliday('corpus_christi', 'Corpus Christi', '✝️', _rel, _world, 'Catholic', _easter(60)),
  WorldHoliday('orthodox_good_friday', 'Orthodox Good Friday', '✝️', _rel, _world, 'Orthodox Christian', _orthodox(-2)),
  WorldHoliday('orthodox_easter', 'Orthodox Easter', '🥚', _rel, _world, 'Orthodox Christian', _orthodox(0)),
  WorldHoliday('assumption', 'Assumption of Mary', '💙', _rel, _world, 'Catholic & Orthodox (Ferragosto in Italy)', _fixed(8, 15)),
  WorldHoliday('all_saints', "All Saints' Day", '🕯️', _rel, _world, 'Christian', _fixed(11, 1)),
  WorldHoliday('all_souls', "All Souls' Day", '🕯️', _rel, _world, 'Catholic', _fixed(11, 2)),
  WorldHoliday('advent', 'First Sunday of Advent', '🕯️', _rel, _world, 'Christian', (y) => [_onOrAfter(y, 11, 27, _sun)]),
  WorldHoliday('immaculate_conception', 'Immaculate Conception', '💙', _rel, _world, 'Catholic', _fixed(12, 8)),
  WorldHoliday('christmas_eve', 'Christmas Eve', '🎄', _rel, _world, 'Christian', _fixed(12, 24)),
  WorldHoliday('christmas', 'Christmas Day', '🎄', _rel, _world, 'Christian (public holiday in 160+ countries)', _fixed(12, 25)),
  WorldHoliday('boxing_day', "Boxing Day / St. Stephen's Day", '🎁', _pub, _world, 'UK, Canada, Australia, Germany & more', _fixed(12, 26)),

  // ── Jewish ──
  WorldHoliday('tu_bishvat', 'Tu BiShvat', '🌳', _rel, _world, 'Jewish', (y) => [_tuBishvat(y)], note: _sundown),
  WorldHoliday('purim', 'Purim', '🎭', _rel, _world, 'Jewish', _fromPassover(-30), note: _sundown),
  WorldHoliday('passover', 'Passover begins', '🍷', _rel, _world, 'Jewish', _fromPassover(0), note: _sundown),
  WorldHoliday('israel_independence', "Yom Ha'atzmaut (Independence Day)", '🇮🇱', _pub, _me, 'Israel', (y) => [_israelIndependence(y)], note: _sundown),
  WorldHoliday('shavuot', 'Shavuot', '🌾', _rel, _world, 'Jewish', _fromPassover(50), note: _sundown),
  WorldHoliday('rosh_hashanah', 'Rosh Hashanah', '🍎', _rel, _world, 'Jewish New Year', _fromRoshHashanah(0), note: _sundown),
  WorldHoliday('yom_kippur', 'Yom Kippur', '🕍', _rel, _world, 'Jewish', _fromRoshHashanah(9), note: _sundown),
  WorldHoliday('sukkot', 'Sukkot begins', '🌿', _rel, _world, 'Jewish', _fromRoshHashanah(14), note: _sundown),
  WorldHoliday('hanukkah', 'Hanukkah begins', '🕎', _rel, _world, 'Jewish (eight nights)', (y) => [hanukkah(y)], note: _sundown),

  // ── Muslim ──
  WorldHoliday('islamic_new_year', 'Islamic New Year', '🌙', _rel, _world, 'Muslim', _islamic(1, 1), approximate: true, note: _moon),
  WorldHoliday('ashura', 'Ashura', '🌙', _rel, _world, 'Muslim', _islamic(1, 10), approximate: true, note: _moon),
  WorldHoliday('mawlid', "Mawlid (the Prophet's Birthday)", '🌙', _rel, _world, 'Muslim (many communities)', _islamic(3, 12), approximate: true, note: _moon),
  WorldHoliday('isra_miraj', "Isra' and Mi'raj", '✨', _rel, _world, 'Muslim', _islamic(7, 27), approximate: true, note: _moon),
  WorldHoliday('ramadan', 'Ramadan begins', '🌙', _rel, _world, 'Muslim (a month of fasting)', _islamic(9, 1), approximate: true, note: _moon),
  WorldHoliday('laylat_al_qadr', 'Laylat al-Qadr', '✨', _rel, _world, 'Muslim', _islamic(9, 27), approximate: true, note: _moon),
  WorldHoliday('eid_al_fitr', 'Eid al-Fitr', '🌙', _rel, _world, 'Muslim (end of Ramadan)', _islamic(10, 1), approximate: true, note: _moon),
  WorldHoliday('arafah', 'Day of Arafah', '🕋', _rel, _world, 'Muslim', _islamic(12, 9), approximate: true, note: _moon),
  WorldHoliday('eid_al_adha', 'Eid al-Adha', '🐑', _rel, _world, 'Muslim', _islamic(12, 10), approximate: true, note: _moon),

  // ── Hindu, Buddhist, Sikh ──
  WorldHoliday('makar_sankranti', 'Makar Sankranti / Pongal', '🪁', _rel, _asia, 'Hindu (India, Nepal)', _fixed(1, 14), approximate: true),
  WorldHoliday('holi', 'Holi', '🎨', _rel, _world, 'Hindu (India, Nepal & diaspora)', _table({2024: '3-25', 2025: '3-14', 2026: '3-4', 2027: '3-22', 2028: '3-11'}), approximate: true),
  WorldHoliday('vaisakhi', 'Vaisakhi', '🌾', _rel, _world, 'Sikh & Punjabi', _fixed(4, 13), approximate: true),
  WorldHoliday('vesak', 'Vesak (Buddha Day)', '☸️', _rel, _world, 'Buddhist (Sri Lanka, Thailand, Malaysia & more)', _table({2024: '5-23', 2025: '5-12', 2026: '5-1', 2027: '5-20', 2028: '5-9'}), approximate: true),
  WorldHoliday('dussehra', 'Dussehra (Vijayadashami)', '🏹', _rel, _world, 'Hindu', _table({2024: '10-12', 2025: '10-2', 2026: '10-20', 2027: '10-9'}), approximate: true),
  WorldHoliday('diwali', 'Diwali', '🪔', _rel, _world, 'Hindu, Sikh & Jain', _table({2024: '11-1', 2025: '10-20', 2026: '11-8', 2027: '10-29', 2028: '10-17', 2029: '11-5', 2030: '10-26'}), approximate: true),
  WorldHoliday('bodhi_day', 'Bodhi Day', '🌳', _rel, _world, 'Buddhist (Japan & more)', _fixed(12, 8)),

  // ── East & Southeast Asia ──
  WorldHoliday('lunar_new_year', 'Lunar New Year', '🧧', _cul, _asia, 'China, Korea (Seollal), Vietnam (Tết) & more', _lunarNewYear),
  WorldHoliday('lantern_festival', 'Lantern Festival', '🏮', _cul, _asia, 'China & Chinese communities', (y) => [for (final d in _lunarNewYear(y)) DateTime(d.year, d.month, d.day + 14)]),
  WorldHoliday('qingming', 'Qingming (Tomb-Sweeping Day)', '🌸', _cul, _asia, 'China, Taiwan, Hong Kong', (y) => [DateTime(y, 4, y % 4 <= 1 ? 4 : 5)], approximate: true),
  WorldHoliday('dragon_boat', 'Dragon Boat Festival', '🐉', _cul, _asia, 'China, Taiwan, Hong Kong & more', _table({2024: '6-10', 2025: '5-31', 2026: '6-19', 2027: '6-9', 2028: '5-28'})),
  WorldHoliday('mid_autumn', 'Mid-Autumn Festival', '🥮', _cul, _asia, 'China, Vietnam, Taiwan & more', _midAutumn),
  WorldHoliday('chuseok', 'Chuseok', '🌕', _pub, _asia, 'South Korea', _midAutumn),
  WorldHoliday('china_national', 'National Day', '🇨🇳', _pub, _asia, 'China', _fixed(10, 1)),
  WorldHoliday('taiwan_national', 'National Day (Double Tenth)', '🇹🇼', _pub, _asia, 'Taiwan', _fixed(10, 10)),
  WorldHoliday('jp_coming_of_age', 'Coming of Age Day', '👘', _pub, _asia, 'Japan', _nth(1, _mon, 2)),
  WorldHoliday('jp_foundation', 'National Foundation Day', '🇯🇵', _pub, _asia, 'Japan', _fixed(2, 11)),
  WorldHoliday('jp_emperor', "Emperor's Birthday", '🇯🇵', _pub, _asia, 'Japan', _fixed(2, 23)),
  WorldHoliday('hinamatsuri', "Hinamatsuri (Girls' Day)", '🎎', _cul, _asia, 'Japan', _fixed(3, 3)),
  WorldHoliday('jp_vernal_equinox', 'Vernal Equinox Day', '🌸', _pub, _asia, 'Japan', (y) => [_equinox(y, march: true)]),
  WorldHoliday('jp_showa', 'Shōwa Day', '🇯🇵', _pub, _asia, 'Japan (Golden Week)', _fixed(4, 29)),
  WorldHoliday('jp_constitution', 'Constitution Memorial Day', '🇯🇵', _pub, _asia, 'Japan (Golden Week)', _fixed(5, 3)),
  WorldHoliday('jp_greenery', 'Greenery Day', '🌳', _pub, _asia, 'Japan (Golden Week)', _fixed(5, 4)),
  WorldHoliday('kodomo_no_hi', "Children's Day", '🎏', _pub, _asia, 'Japan, South Korea', _fixed(5, 5)),
  WorldHoliday('tanabata', 'Tanabata', '🎋', _cul, _asia, 'Japan', _fixed(7, 7)),
  WorldHoliday('jp_marine', 'Marine Day', '🌊', _pub, _asia, 'Japan', _nth(7, _mon, 3)),
  WorldHoliday('jp_mountain', 'Mountain Day', '⛰️', _pub, _asia, 'Japan', _fixed(8, 11)),
  WorldHoliday('obon', 'Obon', '🏮', _cul, _asia, 'Japan (Aug 13–16)', _fixed(8, 13)),
  WorldHoliday('jp_aged', 'Respect for the Aged Day', '🍵', _pub, _asia, 'Japan', _nth(9, _mon, 3)),
  WorldHoliday('jp_autumn_equinox', 'Autumnal Equinox Day', '🍁', _pub, _asia, 'Japan', (y) => [_equinox(y, march: false)]),
  WorldHoliday('jp_sports', 'Sports Day', '🏃', _pub, _asia, 'Japan', _nth(10, _mon, 2)),
  WorldHoliday('jp_culture', 'Culture Day', '🎨', _pub, _asia, 'Japan', _fixed(11, 3)),
  WorldHoliday('shichi_go_san', 'Shichi-Go-San', '👘', _cul, _asia, 'Japan', _fixed(11, 15)),
  WorldHoliday('jp_labour_thanks', 'Labour Thanksgiving Day', '🙏', _pub, _asia, 'Japan', _fixed(11, 23)),
  WorldHoliday('kr_independence', 'Independence Movement Day', '🇰🇷', _pub, _asia, 'South Korea', _fixed(3, 1)),
  WorldHoliday('kr_buddha', "Buddha's Birthday", '🪷', _pub, _asia, 'South Korea', _table({2024: '5-15', 2025: '5-5', 2026: '5-24'})),
  WorldHoliday('kr_memorial', 'Memorial Day', '🇰🇷', _pub, _asia, 'South Korea', _fixed(6, 6)),
  WorldHoliday('kr_liberation', 'Liberation Day (Gwangbokjeol)', '🇰🇷', _pub, _asia, 'South Korea', _fixed(8, 15)),
  WorldHoliday('kr_foundation', 'National Foundation Day (Gaecheonjeol)', '🇰🇷', _pub, _asia, 'South Korea', _fixed(10, 3)),
  WorldHoliday('kr_hangul', 'Hangul Day', '🔤', _pub, _asia, 'South Korea', _fixed(10, 9)),
  WorldHoliday('mn_naadam', 'Naadam', '🏹', _pub, _asia, 'Mongolia (Jul 11–15)', _fixed(7, 11)),
  WorldHoliday('songkran', 'Songkran (Thai New Year)', '💦', _pub, _asia, 'Thailand, Laos, Myanmar, Cambodia (Apr 13–15)', _fixed(4, 13)),
  WorldHoliday('th_king', "King's Birthday", '🇹🇭', _pub, _asia, 'Thailand', _fixed(7, 28)),
  WorldHoliday('vn_reunification', 'Reunification Day', '🇻🇳', _pub, _asia, 'Vietnam', _fixed(4, 30)),
  WorldHoliday('vn_national', 'National Day', '🇻🇳', _pub, _asia, 'Vietnam', _fixed(9, 2)),
  WorldHoliday('ph_independence', 'Independence Day', '🇵🇭', _pub, _asia, 'Philippines', _fixed(6, 12)),
  WorldHoliday('ph_rizal', 'Rizal Day', '🇵🇭', _pub, _asia, 'Philippines', _fixed(12, 30)),
  WorldHoliday('id_kartini', 'Kartini Day', '🌺', _cul, _asia, 'Indonesia', _fixed(4, 21)),
  WorldHoliday('id_independence', 'Independence Day', '🇮🇩', _pub, _asia, 'Indonesia', _fixed(8, 17)),
  WorldHoliday('sg_national', 'National Day', '🇸🇬', _pub, _asia, 'Singapore', _fixed(8, 9)),
  WorldHoliday('my_merdeka', 'Merdeka Day', '🇲🇾', _pub, _asia, 'Malaysia', _fixed(8, 31)),
  WorldHoliday('my_malaysia_day', 'Malaysia Day', '🇲🇾', _pub, _asia, 'Malaysia', _fixed(9, 16)),

  // ── South Asia ──
  WorldHoliday('in_republic', 'Republic Day', '🇮🇳', _pub, _asia, 'India', _fixed(1, 26)),
  WorldHoliday('lk_independence', 'Independence Day', '🇱🇰', _pub, _asia, 'Sri Lanka', _fixed(2, 4)),
  WorldHoliday('pk_pakistan_day', 'Pakistan Day', '🇵🇰', _pub, _asia, 'Pakistan', _fixed(3, 23)),
  WorldHoliday('bd_independence', 'Independence Day', '🇧🇩', _pub, _asia, 'Bangladesh', _fixed(3, 26)),
  WorldHoliday('sinhala_tamil_new_year', 'Sinhala & Tamil New Year / Pohela Boishakh', '🌅', _cul, _asia, 'Sri Lanka, Bangladesh, India (Bengal, Tamil Nadu)', _fixed(4, 14), approximate: true),
  WorldHoliday('pk_independence', 'Independence Day', '🇵🇰', _pub, _asia, 'Pakistan', _fixed(8, 14)),
  WorldHoliday('in_independence', 'Independence Day', '🇮🇳', _pub, _asia, 'India', _fixed(8, 15)),
  WorldHoliday('in_gandhi', 'Gandhi Jayanti', '🕊️', _pub, _asia, 'India', _fixed(10, 2)),
  WorldHoliday('bd_victory', 'Victory Day', '🇧🇩', _pub, _asia, 'Bangladesh', _fixed(12, 16)),

  // ── Middle East ──
  WorldHoliday('nowruz', 'Nowruz (Persian New Year)', '🌷', _cul, _me, 'Iran, Afghanistan, Central Asia, Kurdish communities & more', (y) => [_equinox(y, march: true)], approximate: true),
  WorldHoliday('sa_founding', 'Founding Day', '🇸🇦', _pub, _me, 'Saudi Arabia', _fixed(2, 22)),
  WorldHoliday('kw_national', 'National Day', '🇰🇼', _pub, _me, 'Kuwait', _fixed(2, 25)),
  WorldHoliday('tr_children', "National Sovereignty and Children's Day", '🇹🇷', _pub, _me, 'Türkiye', _fixed(4, 23)),
  WorldHoliday('jo_independence', 'Independence Day', '🇯🇴', _pub, _me, 'Jordan', _fixed(5, 25)),
  WorldHoliday('tr_victory', 'Victory Day', '🇹🇷', _pub, _me, 'Türkiye', _fixed(8, 30)),
  WorldHoliday('sa_national', 'National Day', '🇸🇦', _pub, _me, 'Saudi Arabia', _fixed(9, 23)),
  WorldHoliday('tr_republic', 'Republic Day', '🇹🇷', _pub, _me, 'Türkiye', _fixed(10, 29)),
  WorldHoliday('lb_independence', 'Independence Day', '🇱🇧', _pub, _me, 'Lebanon', _fixed(11, 22)),
  WorldHoliday('ae_national', 'National Day', '🇦🇪', _pub, _me, 'United Arab Emirates', _fixed(12, 2)),
  WorldHoliday('qa_national', 'National Day', '🇶🇦', _pub, _me, 'Qatar', _fixed(12, 18)),

  // ── Africa ──
  WorldHoliday('ethiopia_timkat', 'Timkat (Epiphany)', '💧', _rel, _africa, 'Ethiopia, Eritrea', (y) => [DateTime(y, 1, (y % 4 == 0) ? 20 : 19)]),
  WorldHoliday('gh_independence', 'Independence Day', '🇬🇭', _pub, _africa, 'Ghana', _fixed(3, 6)),
  WorldHoliday('za_human_rights', 'Human Rights Day', '🇿🇦', _pub, _africa, 'South Africa', _fixed(3, 21)),
  WorldHoliday('sn_independence', 'Independence Day', '🇸🇳', _pub, _africa, 'Senegal', _fixed(4, 4)),
  WorldHoliday('sham_el_nessim', 'Sham el-Nessim', '🌼', _cul, _africa, 'Egypt', _orthodox(1)),
  WorldHoliday('zw_independence', 'Independence Day', '🇿🇼', _pub, _africa, 'Zimbabwe', _fixed(4, 18)),
  WorldHoliday('tz_union', 'Union Day', '🇹🇿', _pub, _africa, 'Tanzania', _fixed(4, 26)),
  WorldHoliday('za_freedom', 'Freedom Day', '🇿🇦', _pub, _africa, 'South Africa', _fixed(4, 27)),
  WorldHoliday('africa_day', 'Africa Day', '🌍', _obs, _africa, 'African Union', _fixed(5, 25)),
  WorldHoliday('ke_madaraka', 'Madaraka Day', '🇰🇪', _pub, _africa, 'Kenya', _fixed(6, 1)),
  WorldHoliday('ng_democracy', 'Democracy Day', '🇳🇬', _pub, _africa, 'Nigeria', _fixed(6, 12)),
  WorldHoliday('za_youth', 'Youth Day', '🇿🇦', _pub, _africa, 'South Africa', _fixed(6, 16)),
  WorldHoliday('cd_independence', 'Independence Day', '🇨🇩', _pub, _africa, 'DR Congo', _fixed(6, 30)),
  WorldHoliday('rw_liberation', 'Liberation Day', '🇷🇼', _pub, _africa, 'Rwanda', _fixed(7, 4)),
  WorldHoliday('dz_independence', 'Independence Day', '🇩🇿', _pub, _africa, 'Algeria', _fixed(7, 5)),
  WorldHoliday('eg_revolution', 'Revolution Day', '🇪🇬', _pub, _africa, 'Egypt', _fixed(7, 23)),
  WorldHoliday('ma_throne', 'Throne Day', '🇲🇦', _pub, _africa, 'Morocco', _fixed(7, 30)),
  WorldHoliday('za_womens', "National Women's Day", '🇿🇦', _pub, _africa, 'South Africa', _fixed(8, 9)),
  WorldHoliday('enkutatash', 'Enkutatash (Ethiopian New Year)', '🌼', _pub, _africa, 'Ethiopia', (y) => [DateTime(y, 9, (y + 1) % 4 == 0 ? 12 : 11)]),
  WorldHoliday('za_heritage', 'Heritage Day', '🇿🇦', _pub, _africa, 'South Africa', _fixed(9, 24)),
  WorldHoliday('ng_independence', 'Independence Day', '🇳🇬', _pub, _africa, 'Nigeria', _fixed(10, 1)),
  WorldHoliday('ug_independence', 'Independence Day', '🇺🇬', _pub, _africa, 'Uganda', _fixed(10, 9)),
  WorldHoliday('ke_mashujaa', 'Mashujaa Day', '🇰🇪', _pub, _africa, 'Kenya', _fixed(10, 20)),
  WorldHoliday('ke_jamhuri', 'Jamhuri Day', '🇰🇪', _pub, _africa, 'Kenya', _fixed(12, 12)),
  WorldHoliday('za_reconciliation', 'Day of Reconciliation', '🇿🇦', _pub, _africa, 'South Africa', _fixed(12, 16)),

  // ── Europe ──
  WorldHoliday('burns_night', 'Burns Night', '🏴󠁧󠁢󠁳󠁣󠁴󠁿', _cul, _europe, 'Scotland', _fixed(1, 25)),
  WorldHoliday('st_david', "St. David's Day", '🏴󠁧󠁢󠁷󠁬󠁳󠁿', _cul, _europe, 'Wales', _fixed(3, 1)),
  WorldHoliday('hu_revolution', '1848 Revolution Day', '🇭🇺', _pub, _europe, 'Hungary', _fixed(3, 15)),
  WorldHoliday('st_patrick', "St. Patrick's Day", '☘️', _pub, _europe, 'Ireland (celebrated worldwide)', _fixed(3, 17)),
  WorldHoliday('gr_independence', 'Independence Day', '🇬🇷', _pub, _europe, 'Greece', _fixed(3, 25)),
  WorldHoliday('st_george', "St. George's Day", '🏴󠁧󠁢󠁥󠁮󠁧󠁿', _cul, _europe, 'England', _fixed(4, 23)),
  WorldHoliday('liberation_it_pt', 'Liberation Day / Freedom Day', '🌹', _pub, _europe, 'Italy, Portugal', _fixed(4, 25)),
  WorldHoliday('nl_kings_day', "King's Day", '🧡', _pub, _europe, 'Netherlands', (y) => [DateTime(y, 4, DateTime(y, 4, 27).weekday == _sun ? 26 : 27)]),
  WorldHoliday('pl_constitution', 'Constitution Day', '🇵🇱', _pub, _europe, 'Poland', _fixed(5, 3)),
  WorldHoliday('nl_liberation', 'Liberation Day', '🇳🇱', _pub, _europe, 'Netherlands', _fixed(5, 5)),
  WorldHoliday('europe_day', 'Europe Day', '🇪🇺', _obs, _europe, 'European Union', _fixed(5, 9)),
  WorldHoliday('victory_day', 'Victory Day', '🎖️', _pub, _europe, 'Russia, Belarus, Kazakhstan & more', _fixed(5, 9)),
  WorldHoliday('no_constitution', 'Constitution Day (Syttende Mai)', '🇳🇴', _pub, _europe, 'Norway', _fixed(5, 17)),
  WorldHoliday('hr_statehood', 'Statehood Day', '🇭🇷', _pub, _europe, 'Croatia', _fixed(5, 30)),
  WorldHoliday('it_republic', 'Republic Day (Festa della Repubblica)', '🇮🇹', _pub, _europe, 'Italy', _fixed(6, 2)),
  WorldHoliday('dk_constitution', 'Constitution Day', '🇩🇰', _pub, _europe, 'Denmark', _fixed(6, 5)),
  WorldHoliday('se_national', 'National Day', '🇸🇪', _pub, _europe, 'Sweden', _fixed(6, 6)),
  WorldHoliday('pt_portugal_day', 'Portugal Day', '🇵🇹', _pub, _europe, 'Portugal', _fixed(6, 10)),
  WorldHoliday('ru_russia_day', 'Russia Day', '🇷🇺', _pub, _europe, 'Russia', _fixed(6, 12)),
  WorldHoliday('is_national', 'National Day', '🇮🇸', _pub, _europe, 'Iceland', _fixed(6, 17)),
  WorldHoliday('midsummer', 'Midsummer Eve', '🌼', _pub, _europe, 'Sweden, Finland', (y) => [_onOrAfter(y, 6, 19, _fri)]),
  WorldHoliday('fr_bastille', 'Bastille Day', '🇫🇷', _pub, _europe, 'France', _fixed(7, 14)),
  WorldHoliday('be_national', 'National Day', '🇧🇪', _pub, _europe, 'Belgium', _fixed(7, 21)),
  WorldHoliday('ch_national', 'Swiss National Day', '🇨🇭', _pub, _europe, 'Switzerland', _fixed(8, 1)),
  WorldHoliday('hu_st_stephen', "St. Stephen's Day", '🇭🇺', _pub, _europe, 'Hungary', _fixed(8, 20)),
  WorldHoliday('ua_independence', 'Independence Day', '🇺🇦', _pub, _europe, 'Ukraine', _fixed(8, 24)),
  WorldHoliday('de_unity', 'German Unity Day', '🇩🇪', _pub, _europe, 'Germany', _fixed(10, 3)),
  WorldHoliday('es_national', 'Fiesta Nacional de España', '🇪🇸', _pub, _europe, 'Spain', _fixed(10, 12)),
  WorldHoliday('at_national', 'National Day', '🇦🇹', _pub, _europe, 'Austria', _fixed(10, 26)),
  WorldHoliday('cz_independence', 'Independent Czechoslovak State Day', '🇨🇿', _pub, _europe, 'Czechia', _fixed(10, 28)),
  WorldHoliday('gr_ochi', 'Ochi Day', '🇬🇷', _pub, _europe, 'Greece', _fixed(10, 28)),
  WorldHoliday('bonfire_night', 'Bonfire Night', '🎆', _cul, _europe, 'United Kingdom', _fixed(11, 5)),
  WorldHoliday('armistice', 'Armistice Day / Remembrance Day', '🌺', _pub, _world, 'France, Belgium, UK, Canada, Australia & more', _fixed(11, 11)),
  WorldHoliday('pl_independence', 'Independence Day', '🇵🇱', _pub, _europe, 'Poland', _fixed(11, 11)),
  WorldHoliday('st_andrew', "St. Andrew's Day", '🏴󠁧󠁢󠁳󠁣󠁴󠁿', _pub, _europe, 'Scotland', _fixed(11, 30)),
  WorldHoliday('ro_national', 'Great Union Day', '🇷🇴', _pub, _europe, 'Romania', _fixed(12, 1)),
  WorldHoliday('st_nicholas', "St. Nicholas' Day", '🎅', _cul, _europe, 'Netherlands, Germany, Belgium & more', _fixed(12, 6)),
  WorldHoliday('fi_independence', 'Independence Day', '🇫🇮', _pub, _europe, 'Finland', _fixed(12, 6)),
  WorldHoliday('st_lucia', "St. Lucia's Day", '🕯️', _cul, _europe, 'Sweden, Norway, Finland', _fixed(12, 13)),

  // ── Americas ──
  WorldHoliday('mlk', 'Martin Luther King Jr. Day', '✊🏿', _pub, _americas, 'United States', _nth(1, _mon, 3)),
  WorldHoliday('mx_constitution', 'Constitution Day', '🇲🇽', _pub, _americas, 'Mexico', _nth(2, _mon, 1)),
  WorldHoliday('presidents_day', "Presidents' Day", '🇺🇸', _pub, _americas, 'United States', _nth(2, _mon, 3)),
  WorldHoliday('ca_family_day', 'Family Day', '👨‍👩‍👧', _pub, _americas, 'Canada (most provinces)', _nth(2, _mon, 3)),
  WorldHoliday('do_independence', 'Independence Day', '🇩🇴', _pub, _americas, 'Dominican Republic', _fixed(2, 27)),
  WorldHoliday('mx_juarez', "Benito Juárez's Birthday", '🇲🇽', _pub, _americas, 'Mexico', _nth(3, _mon, 3)),
  WorldHoliday('br_tiradentes', 'Tiradentes Day', '🇧🇷', _pub, _americas, 'Brazil', _fixed(4, 21)),
  WorldHoliday('cinco_de_mayo', 'Cinco de Mayo', '🇲🇽', _cul, _americas, 'Mexico (Puebla), United States', _fixed(5, 5)),
  WorldHoliday('py_independence', 'Independence Day', '🇵🇾', _pub, _americas, 'Paraguay', _fixed(5, 15)),
  WorldHoliday('ca_victoria', 'Victoria Day', '🇨🇦', _pub, _americas, 'Canada', (y) => [_onOrBefore(y, 5, 24, _mon)]),
  WorldHoliday('ar_may_revolution', 'May Revolution Day', '🇦🇷', _pub, _americas, 'Argentina', _fixed(5, 25)),
  WorldHoliday('us_memorial', 'Memorial Day', '🇺🇸', _pub, _americas, 'United States', _nth(5, _mon, -1)),
  WorldHoliday('ar_flag', 'Flag Day', '🇦🇷', _pub, _americas, 'Argentina', _fixed(6, 20)),
  WorldHoliday('juneteenth', 'Juneteenth', '✊🏾', _pub, _americas, 'United States', _fixed(6, 19)),
  WorldHoliday('ca_canada_day', 'Canada Day', '🇨🇦', _pub, _americas, 'Canada', _fixed(7, 1)),
  WorldHoliday('us_independence', 'Independence Day', '🇺🇸', _pub, _americas, 'United States', _fixed(7, 4)),
  WorldHoliday('ve_independence', 'Independence Day', '🇻🇪', _pub, _americas, 'Venezuela', _fixed(7, 5)),
  WorldHoliday('ar_independence', 'Independence Day', '🇦🇷', _pub, _americas, 'Argentina', _fixed(7, 9)),
  WorldHoliday('co_independence', 'Independence Day', '🇨🇴', _pub, _americas, 'Colombia', _fixed(7, 20)),
  WorldHoliday('pe_independence', 'Independence Day (Fiestas Patrias)', '🇵🇪', _pub, _americas, 'Peru', _fixed(7, 28)),
  WorldHoliday('emancipation_day', 'Emancipation Day', '⛓️‍💥', _pub, _americas, 'Caribbean (Jamaica, Barbados, Trinidad & more), Canada', _fixed(8, 1)),
  WorldHoliday('jm_independence', 'Independence Day', '🇯🇲', _pub, _americas, 'Jamaica', _fixed(8, 6)),
  WorldHoliday('bo_independence', 'Independence Day', '🇧🇴', _pub, _americas, 'Bolivia', _fixed(8, 6)),
  WorldHoliday('ec_independence', 'Independence Day', '🇪🇨', _pub, _americas, 'Ecuador', _fixed(8, 10)),
  WorldHoliday('uy_independence', 'Independence Day', '🇺🇾', _pub, _americas, 'Uruguay', _fixed(8, 25)),
  WorldHoliday('tt_independence', 'Independence Day', '🇹🇹', _pub, _americas, 'Trinidad and Tobago', _fixed(8, 31)),
  WorldHoliday('labor_day', 'Labor Day', '🛠️', _pub, _americas, 'United States, Canada', _nth(9, _mon, 1)),
  WorldHoliday('br_independence', 'Independence Day', '🇧🇷', _pub, _americas, 'Brazil', _fixed(9, 7)),
  WorldHoliday('central_america_independence', 'Independence Day', '🌎', _pub, _americas, 'Guatemala, Honduras, El Salvador, Nicaragua, Costa Rica', _fixed(9, 15)),
  WorldHoliday('mx_independence', 'Independence Day', '🇲🇽', _pub, _americas, 'Mexico', _fixed(9, 16)),
  WorldHoliday('cl_fiestas_patrias', 'Fiestas Patrias', '🇨🇱', _pub, _americas, 'Chile', _fixed(9, 18)),
  WorldHoliday('ca_truth_reconciliation', 'National Day for Truth and Reconciliation', '🧡', _pub, _americas, 'Canada', _fixed(9, 30)),
  WorldHoliday('ca_thanksgiving', 'Thanksgiving', '🦃', _pub, _americas, 'Canada', _nth(10, _mon, 2)),
  WorldHoliday('us_indigenous_columbus', "Indigenous Peoples' Day / Columbus Day", '🪶', _pub, _americas, 'United States', _nth(10, _mon, 2)),
  WorldHoliday('dia_de_la_raza', 'Día de la Raza / Día de la Diversidad Cultural', '🌎', _pub, _americas, 'Latin America', _fixed(10, 12)),
  WorldHoliday('br_aparecida', 'Our Lady of Aparecida', '🇧🇷', _pub, _americas, 'Brazil', _fixed(10, 12)),
  WorldHoliday('dia_muertos', 'Día de Muertos', '💀', _cul, _americas, 'Mexico & more (Nov 1–2)', _fixed(11, 2)),
  WorldHoliday('us_veterans', 'Veterans Day', '🇺🇸', _pub, _americas, 'United States', _fixed(11, 11)),
  WorldHoliday('br_republic', 'Republic Proclamation Day', '🇧🇷', _pub, _americas, 'Brazil', _fixed(11, 15)),
  WorldHoliday('mx_revolution', 'Revolution Day', '🇲🇽', _pub, _americas, 'Mexico', _nth(11, _mon, 3)),
  WorldHoliday('br_black_consciousness', 'Black Consciousness Day', '✊🏿', _pub, _americas, 'Brazil', _fixed(11, 20)),
  WorldHoliday('us_thanksgiving', 'Thanksgiving', '🦃', _pub, _americas, 'United States', _nth(11, _thu, 4)),
  WorldHoliday('guadalupe', 'Day of the Virgin of Guadalupe', '🌹', _rel, _americas, 'Mexico', _fixed(12, 12)),
  WorldHoliday('kwanzaa', 'Kwanzaa begins', '🕯️', _cul, _americas, 'African-American & diaspora (Dec 26–Jan 1)', _fixed(12, 26)),

  // ── Oceania ──
  WorldHoliday('australia_day', 'Australia Day', '🇦🇺', _pub, _oceania, 'Australia', _fixed(1, 26)),
  WorldHoliday('waitangi', 'Waitangi Day', '🇳🇿', _pub, _oceania, 'New Zealand', _fixed(2, 6)),
  WorldHoliday('anzac', 'Anzac Day', '🌺', _pub, _oceania, 'Australia, New Zealand', _fixed(4, 25)),
  WorldHoliday('ws_independence', 'Independence Day', '🇼🇸', _pub, _oceania, 'Samoa', _fixed(6, 1)),
  WorldHoliday('au_kings_birthday', "King's Birthday", '👑', _pub, _oceania, 'Australia (most states)', _nth(6, _mon, 2)),
  WorldHoliday('matariki', 'Matariki (Māori New Year)', '✨', _pub, _oceania, 'New Zealand', _table({2024: '6-28', 2025: '6-20', 2026: '7-10', 2027: '6-25', 2028: '7-14'})),
  WorldHoliday('pg_independence', 'Independence Day', '🇵🇬', _pub, _oceania, 'Papua New Guinea', _fixed(9, 16)),
  WorldHoliday('fj_fiji_day', 'Fiji Day', '🇫🇯', _pub, _oceania, 'Fiji', _fixed(10, 10)),
  WorldHoliday('nz_labour', 'Labour Day', '🇳🇿', _pub, _oceania, 'New Zealand', _nth(10, _mon, 4)),
];

// ───────────────────────────── Lookup ─────────────────────────────

final _byYear = <int, Map<int, List<WorldHoliday>>>{};

int _key(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

Map<int, List<WorldHoliday>> _year(int y) => _byYear.putIfAbsent(y, () {
  final m = <int, List<WorldHoliday>>{};
  for (final h in worldHolidays) {
    for (final d in h.dates(y)) {
      if (d.year == y) (m[_key(d)] ??= []).add(h);
    }
  }
  // Public holidays first, then religious, cultural, international days.
  for (final list in m.values) {
    list.sort((a, b) => a.kind.index.compareTo(b.kind.index));
  }
  return m;
});

/// Every holiday on [day], public holidays first.
List<WorldHoliday> worldHolidaysOn(DateTime day) => _year(day.year)[_key(day)] ?? const [];
