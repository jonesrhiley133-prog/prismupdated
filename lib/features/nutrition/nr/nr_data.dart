// Nourish data: record kinds, settings, and read models over tracker records.
//
// Everything is stored as tracker records (synced, backed up, exported with
// the rest of Prism). Older Nourish data keeps working unchanged: meals
// (`nutri.meal`), drinks (`nutri.drink`), saved foods (`nutri.food`),
// collections, categories, beverages and settings are read with their
// original fields; new features only add fields and kinds.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/finance/providers/finance_providers.dart';
import 'package:prism_plurality/features/finance/utils/finance.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_catalog.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_finance.dart';
import 'package:prism_plurality/features/trackers/providers/tracker_providers.dart';
import 'package:prism_plurality/features/trackers/tracker_kinds.dart';

abstract final class NrKind {
  static const meal = TrackerKind.nutriMeal;
  static const drink = TrackerKind.nutriDrink;
  static const food = TrackerKind.nutriFood;
  static const collection = TrackerKind.nutriCollection;
  static const category = TrackerKind.nutriCategory;
  static const beverage = TrackerKind.nutriBeverage;
  static const settings = TrackerKind.nutriSettings;
  static const container = 'nutri.container';
  static const restaurant = 'nutri.restaurant';
  static const menuItem = 'nutri.menuItem';
  static const savedOrder = 'nutri.savedOrder';
  static const recipe = 'nutri.recipe';
  static const pantry = 'nutri.pantry';
  static const shopList = 'nutri.shopList';
  static const shopItem = 'nutri.shopItem';
  static const plan = 'nutri.plan';
  static const profile = 'nutri.profile';
  static const journal = 'nutri.journal';

  /// Kinds that are library/configuration (kept on a data reset of logs).
  static const permanent = [
    food,
    collection,
    category,
    beverage,
    settings,
    container,
    restaurant,
    menuItem,
    savedOrder,
    recipe,
    profile,
  ];

  /// Kinds that are things that happened or are planned.
  static const activity = [meal, drink, pantry, shopList, shopItem, plan, journal];
}

bool nrEs(BuildContext c) => Localizations.localeOf(c).languageCode == 'es';
String nrL(BuildContext c, String en, String es) => nrEs(c) ? es : en;

DateTime nrDay(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime nrWhen(TrackerRecord r) => r.occurredAt ?? r.createdAt;

List<TrackerRecord> _rows(Ref ref, String kind) => ref.watch(trackerKindProvider(kind)).value ?? const [];

// ── Tabs, sections, quick actions, fields ───────────────────────────────────

const nrTabs = <(String, IconData, String, String)>[
  ('today', Icons.today_outlined, 'Today', 'Hoy'),
  ('meals', Icons.restaurant_menu_outlined, 'Meals', 'Comidas'),
  ('drinks', Icons.local_drink_outlined, 'Drinks', 'Bebidas'),
  ('restaurants', Icons.storefront_outlined, 'Restaurants', 'Restaurantes'),
  ('library', Icons.menu_book_outlined, 'Food Library', 'Biblioteca'),
  ('recipes', Icons.receipt_long_outlined, 'Recipes', 'Recetas'),
  ('planner', Icons.calendar_view_week_outlined, 'Meal Planner', 'Planificador'),
  ('pantry', Icons.kitchen_outlined, 'Pantry', 'Despensa'),
  ('shopping', Icons.shopping_basket_outlined, 'Shopping', 'Compras'),
  ('insights', Icons.insights_outlined, 'Insights', 'Patrones'),
];

const nrTodaySections = <(String, String, String)>[
  ('banner', 'Greeting', 'Saludo'),
  ('overview', 'Today’s overview', 'Resumen de hoy'),
  ('hydration', 'Hydration', 'Hidratación'),
  ('timeline', 'Today’s meals', 'Comidas de hoy'),
  ('nutrition', 'Nutrition breakdown', 'Desglose nutricional'),
  ('quick', 'Quick log', 'Registro rápido'),
  ('goals', 'Goals and trackers', 'Metas y seguimiento'),
  ('insights', 'Insights', 'Patrones'),
  ('planned', 'Planned meals', 'Comidas planificadas'),
  ('recent', 'Recently logged', 'Registrado hace poco'),
  ('favorites', 'Favorites', 'Favoritos'),
  ('orders', 'Recent restaurant orders', 'Pedidos recientes'),
  ('spending', 'Food spending', 'Gasto en comida'),
  ('reminders', 'Reminders', 'Recordatorios'),
  ('journal', 'Food journal', 'Diario de comida (notas)'),
];

const nrLayouts = <(String, IconData, String, String)>[
  ('timeline', Icons.timeline, 'Daily timeline', 'Línea del día'),
  ('diary', Icons.view_agenda_outlined, 'Meal diary', 'Diario por comidas'),
  ('compact', Icons.view_list_outlined, 'Compact list', 'Lista compacta'),
  ('photo', Icons.photo_library_outlined, 'Photo journal', 'Diario de fotos'),
  ('overview', Icons.dashboard_customize_outlined, 'Personalized overview', 'Resumen personal'),
];

const nrQuickActions = <(String, IconData, String, String)>[
  ('log', Icons.add, 'Log food', 'Registrar comida'),
  ('drink', Icons.local_drink_outlined, 'Drink', 'Bebida'),
  ('quicktext', Icons.short_text, 'Quick text', 'Texto rápido'),
  ('order', Icons.storefront_outlined, 'Restaurant order', 'Pedido'),
  ('scan', Icons.qr_code_scanner, 'Scan barcode', 'Escanear'),
  ('photo', Icons.photo_camera_outlined, 'Photo', 'Foto'),
  ('recipe', Icons.receipt_long_outlined, 'From recipe', 'De receta'),
  ('again', Icons.replay, 'Repeat a meal', 'Repetir comida'),
  ('journal', Icons.edit_note, 'Journal', 'Diario'),
  ('shopping', Icons.shopping_basket_outlined, 'Shopping', 'Compras'),
];

/// Optional logging fields (key, en, es). Forms choose which are shown.
const nrLogFields = <(String, String, String)>[
  ('cat', 'Meal category', 'Categoría'),
  ('time', 'Date and time', 'Fecha y hora'),
  ('who', 'Headmates', 'Integrantes'),
  ('serving', 'Serving', 'Ración'),
  ('ingredients', 'Ingredients', 'Ingredientes'),
  ('prep', 'Preparation', 'Preparación'),
  ('temp', 'Temperature', 'Temperatura'),
  ('texture', 'Texture', 'Textura'),
  ('taste', 'Taste', 'Sabor'),
  ('enjoy', 'Enjoyment', 'Disfrute'),
  ('appetite', 'Appetite', 'Apetito'),
  ('diet', 'Dietary tags', 'Etiquetas dietéticas'),
  ('allergens', 'Allergens', 'Alérgenos'),
  ('sensitivities', 'Sensitivities', 'Sensibilidades'),
  ('comfort', 'Digestive comfort', 'Comodidad digestiva'),
  ('mood', 'Mood before and after', 'Ánimo antes y después'),
  ('location', 'Location', 'Lugar'),
  ('restaurant', 'Restaurant', 'Restaurante'),
  ('price', 'Price', 'Precio'),
  ('photos', 'Photos', 'Fotos'),
  ('nutrition', 'Nutrition', 'Nutrición'),
  ('notes', 'Notes', 'Notas'),
  ('tags', 'Tags', 'Etiquetas'),
];

/// A logging form: which optional fields appear.
class NrForm {
  const NrForm(this.id, this.name, this.fields, {this.builtIn = false, this.custom = const []});
  final String id;
  final String name;
  final List<String> fields;

  /// Custom field ids shown in this form.
  final List<String> custom;
  final bool builtIn;

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'fields': fields, 'custom': custom};

  static NrForm? fromJson(Object? v) {
    if (v is! Map || v['id'] is! String) return null;
    return NrForm(
      v['id'] as String,
      v['name'] as String? ?? '',
      [
        for (final x in (v['fields'] as List? ?? const []))
          if (x is String) x,
      ],
      custom: [
        for (final x in (v['custom'] as List? ?? const []))
          if (x is String) x,
      ],
    );
  }
}

List<NrForm> nrBuiltInForms(BuildContext c) => [
  NrForm('quick', nrL(c, 'Quick', 'Rápido'), const ['cat', 'time', 'who'], builtIn: true),
  NrForm('standard', nrL(c, 'Standard', 'Estándar'), const [
    'cat',
    'time',
    'who',
    'serving',
    'enjoy',
    'price',
    'photos',
    'notes',
  ], builtIn: true),
  NrForm('sensory', nrL(c, 'Sensory', 'Sensorial'), const [
    'cat',
    'time',
    'who',
    'texture',
    'temp',
    'taste',
    'enjoy',
    'comfort',
    'notes',
  ], builtIn: true),
  NrForm('restaurant', nrL(c, 'Eating out', 'Comer fuera'), const [
    'cat',
    'time',
    'who',
    'restaurant',
    'price',
    'enjoy',
    'photos',
    'notes',
  ], builtIn: true),
  NrForm('detailed', nrL(c, 'Everything', 'Todo'), [for (final f in nrLogFields) f.$1], builtIn: true),
];

/// A user-made logging field.
class NrCustomField {
  const NrCustomField(this.id, this.label, this.type, {this.options = const []});
  final String id;
  final String label;

  /// text, number, scale (1–5), choice, toggle.
  final String type;
  final List<String> options;

  Map<String, Object?> toJson() => {'id': id, 'label': label, 'type': type, if (options.isNotEmpty) 'options': options};

  static NrCustomField? fromJson(Object? v) {
    if (v is! Map || v['id'] is! String) return null;
    return NrCustomField(
      v['id'] as String,
      v['label'] as String? ?? '',
      v['type'] as String? ?? 'text',
      options: [
        for (final x in (v['options'] as List? ?? const []))
          if (x is String) x,
      ],
    );
  }
}

/// A gentle, optional daily goal. Most are checked automatically from what
/// was logged; `manual` ones are ticked by hand. None of them count streaks.
class NrGoal {
  const NrGoal(this.id, this.type, {this.label, this.n, this.key, this.min, this.max});
  final String id;

  /// water, meals, variety, enjoy, newfood, nutrient, manual.
  final String type;
  final String? label;
  final int? n;
  final String? key;
  final num? min;
  final num? max;

  Map<String, Object?> toJson() => {
    'id': id,
    'type': type,
    'label': ?label,
    'n': ?n,
    'key': ?key,
    'min': ?min,
    'max': ?max,
  };

  static NrGoal? fromJson(Object? v) {
    if (v is! Map || v['id'] is! String || v['type'] is! String) return null;
    return NrGoal(
      v['id'] as String,
      v['type'] as String,
      label: v['label'] as String?,
      n: (v['n'] as num?)?.toInt(),
      key: v['key'] as String?,
      min: v['min'] as num?,
      max: v['max'] as num?,
    );
  }
}

// ── Settings ─────────────────────────────────────────────────────────────────

/// Finance mode for priced purchases.
abstract final class NrFinMode {
  static const ask = 'ask';
  static const auto = 'auto';
  static const never = 'never';
}

class NrSettings {
  const NrSettings(this.record);
  final TrackerRecord? record;

  Map<String, dynamic> get _f => record?.fields ?? const {};
  List<String> _ls(String k) => [
    for (final x in (_f[k] as List? ?? const []))
      if (x is String) x,
  ];
  bool _b(String k, bool d) => _f[k] is bool ? _f[k] as bool : d;
  String _s(String k, String d) => _f[k] is String ? _f[k] as String : d;

  /// Tab order (all tabs, visible or not).
  List<String> get tabOrder {
    final saved = [
      for (final k in _ls('tabs'))
        if (nrTabs.any((t) => t.$1 == k)) k,
    ];
    return [
      ...saved,
      for (final t in nrTabs)
        if (!saved.contains(t.$1)) t.$1,
    ];
  }

  Set<String> get hiddenTabs => _ls('hiddenTabs').toSet()..remove('today');
  List<String> get visibleTabs => [
    for (final t in tabOrder)
      if (!hiddenTabs.contains(t)) t,
  ];

  String get layout => _s('layout', 'timeline');
  List<String> get sectionOrder {
    final saved = [
      for (final k in _ls('sections'))
        if (nrTodaySections.any((t) => t.$1 == k)) k,
    ];
    // Keys added in later versions slot in after their default neighbour.
    final out = [...saved];
    for (final (i, t) in nrTodaySections.indexed) {
      if (out.contains(t.$1)) continue;
      final before = i == 0 ? -1 : out.indexOf(nrTodaySections[i - 1].$1);
      out.insert(before + 1, t.$1);
    }
    return out;
  }

  Set<String> get hiddenSections => {..._ls('hiddenSections'), if (!spending) 'spending', if (!journal) 'journal'};

  List<String> get quick {
    final q = _ls('quick');
    return q.isEmpty ? const ['log', 'drink', 'quicktext', 'order', 'scan', 'again'] : q;
  }

  String get defaultForm => _s('defaultForm', 'standard');
  String get defaultMethod => _s('defaultMethod', 'manual');
  List<NrForm> get customForms => [for (final x in (_f['forms'] as List? ?? const [])) ?NrForm.fromJson(x)];
  List<NrCustomField> get customFields => [
    for (final x in (_f['fields'] as List? ?? const [])) ?NrCustomField.fromJson(x),
  ];
  List<String> get customUnits => _ls('units');
  List<String> get customStorage => _ls('storages');

  // Hydration (keys shared with the earlier Nourish).
  String get volumeUnit => _s('unit', 'ml');
  int? get goalMl => (_f['goalMl'] as num?)?.toInt();
  bool get hydrationHistory => _b('hydrationHistory', true);
  bool get remindersOn => _b('reminders', false);
  int get reminderStart => (_f['remStart'] as num?)?.toInt() ?? 9 * 60;
  int get reminderEnd => (_f['remEnd'] as num?)?.toInt() ?? 21 * 60;
  int get reminderEvery => (_f['remEvery'] as num?)?.toInt() ?? 120;

  // Nutrition.
  bool get showNutrition => _f['showNutrition'] != false;
  bool get showEnergy => _b('showEnergy', true) && !gentle;

  /// Gentle mode: variety, hydration and enjoyment first; no energy figures
  /// or nutrient totals anywhere. Recommended for younger users.
  bool get gentle => _b('gentle', false);

  /// Optional reference ranges the person set (key → min, max). Shown as
  /// reference only and hidden entirely in gentle mode.
  Map<String, (num?, num?)> get refs {
    if (gentle || !showNutrition || _f['refs'] is! Map) return const {};
    return {
      for (final e in (_f['refs'] as Map).entries)
        if (e.key is String && e.value is Map)
          e.key as String: ((e.value as Map)['min'] as num?, (e.value as Map)['max'] as num?),
    };
  }

  /// Gentle goals. Nutrient goals are left out in gentle mode.
  List<NrGoal> get goals {
    final raw = _f['goals'];
    final list = raw is List
        ? [for (final x in raw) ?NrGoal.fromJson(x)]
        : [
            if (goalMl != null) const NrGoal('water', 'water'),
            const NrGoal('enjoy', 'enjoy'),
            const NrGoal('variety', 'variety', n: 3),
          ];
    return [
      for (final g in list)
        if (g.type != 'nutrient' || (showNutrition && !gentle)) g,
    ];
  }

  bool get goalsCustomised => _f['goals'] is List;

  /// Manually ticked goals by day (yyyy-mm-dd → goal ids).
  Set<String> checksOn(String day) => {
    for (final x in ((_f['checks'] as Map?)?[day] as List? ?? const []))
      if (x is String) x,
  };

  Map<String, dynamic> get rawChecks => _f['checks'] is Map ? Map<String, dynamic>.from(_f['checks'] as Map) : {};

  List<String> get metrics {
    final m = _ls('metrics');
    return m.isEmpty ? const ['protein', 'carbs', 'fat', 'fiber'] : m;
  }

  // Body-wide needs (apply to everyone), separate from headmate preferences.
  List<String> get bodyAllergies => _ls('bodyAllergies');
  List<String> get medicalDiet => _ls('restrictions');
  List<String> get sensitivities => _ls('sensitivities');
  String? get preferences => _f['prefs'] as String?;

  // Finances.
  String get finMode => _s('finMode', NrFinMode.ask);
  String? get finAccount => _f['finAccount'] as String?;
  String get finCategory => _s('finCategory', 'dining');
  String get finGroceryCategory => _s('finGroceryCategory', 'groceries');
  bool get finRemember => _b('finRemember', true);
  String? get finLastAccount => _f['finLastAccount'] as String?;
  bool get finTaxTip => _b('finTaxTip', true);
  bool get finDelivery => _b('finDelivery', true);
  bool get finGroceries => _b('finGroceries', true);
  bool get finDrinks => _b('finDrinks', true);
  bool get finHomemade => _b('finHomemade', false);
  String? get preferredAccount => finRemember ? (finLastAccount ?? finAccount) : finAccount;

  // Other.
  bool get spending => _b('spending', true);
  bool get journal => _b('journal', true);
  bool get pantryDeduct => _b('pantryDeduct', false);
  bool get expiryReminders => _b('expiryReminders', false);
  bool get lowStockReminders => _b('lowStock', false);
  bool get onlineLookup => _b('onlineLookup', false);
  bool get hidePrices => _b('hidePrices', false);
  bool get filterToFronter => _b('filterToFronter', false);
  List<String> get mealSlots => _ls('mealSlots');
}

final nrSettingsProvider = Provider<NrSettings>((ref) {
  final rows = _rows(ref, NrKind.settings);
  return NrSettings(rows.isEmpty ? null : rows.first);
});

// ── Meal categories ─────────────────────────────────────────────────────────

class NrMealCat {
  const NrMealCat(this.id, this.name, this.icon, {this.record});
  final String id;
  final String name;
  final IconData icon;
  final TrackerRecord? record;
}

const _builtInCats = <(String, String, String, IconData)>[
  ('breakfast', 'Breakfast', 'Desayuno', Icons.egg_alt_outlined),
  ('lunch', 'Lunch', 'Almuerzo', Icons.lunch_dining_outlined),
  ('dinner', 'Dinner', 'Cena', Icons.dinner_dining_outlined),
  ('snack', 'Snacks', 'Tentempiés', Icons.cookie_outlined),
];

final nrMealCatsProvider = Provider.family<List<NrMealCat>, String>((ref, lang) {
  final custom = _rows(ref, NrKind.category);
  return [
    for (final (id, en, es, icon) in _builtInCats) NrMealCat(id, lang == 'es' ? es : en, icon),
    for (final c in custom.reversed) NrMealCat(c.id, c.title, Icons.restaurant_outlined, record: c),
  ];
});

/// Breakfast before 11, lunch before 16, dinner before 22, else snack.
String nrGuessCat(DateTime t) => t.hour < 11
    ? 'breakfast'
    : t.hour < 16
    ? 'lunch'
    : t.hour < 22
    ? 'dinner'
    : 'snack';

// ── Logs ─────────────────────────────────────────────────────────────────────

final nrMealsProvider = Provider<List<TrackerRecord>>((ref) => _rows(ref, NrKind.meal));
final nrDrinksProvider = Provider<List<TrackerRecord>>((ref) => _rows(ref, NrKind.drink));

/// Members a log belongs to: its owner plus anyone else who shared it.
/// One record, however many headmates were there.
Set<String> nrMembersOf(TrackerRecord r) => {?r.memberId, ...r.strings('members')};

bool nrMatchesMember(TrackerRecord r, String? member) {
  if (member == null) return true;
  if (member == 'system') return nrMembersOf(r).isEmpty;
  return nrMembersOf(r).contains(member);
}

/// Nutrition values a record actually has. Missing keys are unknown, never 0.
Map<String, num> nrNutrition(TrackerRecord r) => r.fields['n'] is Map
    ? {
        for (final e in (r.fields['n'] as Map).entries)
          if (e.key is String && e.value is num) e.key as String: e.value as num,
      }
    : const {};

/// Order lines on a restaurant meal.
class NrOrderItem {
  const NrOrderItem({
    required this.name,
    this.qty = 1,
    this.size,
    this.price,
    this.menuId,
    this.add = const [],
    this.remove = const [],
    this.note,
    this.memberId,
  });
  final String name;
  final int qty;
  final String? size;

  /// Price of one, in cents (null when not entered).
  final int? price;
  final String? menuId;
  final List<String> add;
  final List<String> remove;
  final String? note;
  final String? memberId;

  int? get lineTotal => price == null ? null : price! * qty;

  Map<String, Object?> toJson() => {
    'name': name,
    if (qty != 1) 'qty': qty,
    'size': ?size,
    'price': ?price,
    'menu': ?menuId,
    if (add.isNotEmpty) 'add': add,
    if (remove.isNotEmpty) 'remove': remove,
    'note': ?note,
    'member': ?memberId,
  };

  static NrOrderItem? fromJson(Object? v) {
    if (v is! Map || v['name'] is! String) return null;
    List<String> ls(String k) => [
      for (final x in (v[k] as List? ?? const []))
        if (x is String) x,
    ];
    return NrOrderItem(
      name: v['name'] as String,
      qty: (v['qty'] as num?)?.toInt() ?? 1,
      size: v['size'] as String?,
      price: (v['price'] as num?)?.toInt(),
      menuId: v['menu'] as String?,
      add: ls('add'),
      remove: ls('remove'),
      note: v['note'] as String?,
      memberId: v['member'] as String?,
    );
  }

  NrOrderItem copyWith({
    int? qty,
    String? size,
    int? price,
    bool clearPrice = false,
    List<String>? add,
    List<String>? remove,
    String? note,
    String? memberId,
    bool clearMember = false,
  }) => NrOrderItem(
    name: name,
    qty: qty ?? this.qty,
    size: size ?? this.size,
    price: clearPrice ? null : (price ?? this.price),
    menuId: menuId,
    add: add ?? this.add,
    remove: remove ?? this.remove,
    note: note ?? this.note,
    memberId: clearMember ? null : (memberId ?? this.memberId),
  );

  String describe() {
    final b = StringBuffer(qty > 1 ? '$qty× $name' : name);
    if (size != null) b.write(' ($size)');
    if (add.isNotEmpty) b.write(' + ${add.join(', ')}');
    if (remove.isNotEmpty) b.write(' − ${remove.join(', ')}');
    return b.toString();
  }
}

List<NrOrderItem> nrOrderItems(TrackerRecord r) => [
  for (final x in (r.fields['items'] as List? ?? const [])) ?NrOrderItem.fromJson(x),
];

/// Sum of the lines that have a price (cents), or null when none do.
int? nrItemsSubtotal(List<NrOrderItem> items) {
  int? sum;
  for (final i in items) {
    final t = i.lineTotal;
    if (t != null) sum = (sum ?? 0) + t;
  }
  return sum;
}

// ── Food templates ──────────────────────────────────────────────────────────

/// A food template: a starter seed (possibly customised) or the user's own.
class NrTemplate {
  NrTemplate({required this.key, this.seed, this.record});
  final String key;
  final NrFoodSeed? seed;

  /// The user's record: their own template, or their edits to a seed.
  final TrackerRecord? record;

  Map<String, dynamic> get _f => record?.fields ?? const {};
  List<String> _ls(String k, List<String> d) => _f[k] is List
      ? [
          for (final x in _f[k] as List)
            if (x is String) x,
        ]
      : d;

  bool get isStarter => seed != null;
  String get name => (record?.title.isNotEmpty ?? false) ? record!.title : (seed?.name ?? '');
  String get group => _f['group'] as String? ?? seed?.group ?? 'homemade';

  /// Default meal category (`cat` on templates saved before 0.64).
  String? get meal => _f['meal'] as String? ?? _f['cat'] as String? ?? seed?.meal;
  String? get cuisine => _f['cuisine'] as String? ?? seed?.cuisine;
  String? get serving => _f['serving'] as String? ?? seed?.serving;
  List<String> get diet => _ls('diet', seed?.diet ?? const []);
  List<String> get allergens => _ls('allergens', seed?.allergens ?? const []);
  List<String> get ingredients => _ls('ingredients', seed?.ingredients ?? const []);
  String? get prep => record?.body;
  Map<String, num> get nutrition => record == null ? const {} : nrNutrition(record!);
  String? get nutritionSource => _f['nSource'] as String?;
  int? get price => (_f['price'] as num?)?.toInt();
  bool get favorite => _f['favorite'] == true;
  bool get archived => _f['archived'] == true;
  List<String> get members => _ls('members', const []);
  String? get image => _ls('media', const []).firstOrNull ?? _f['image'] as String?;
  String? get barcode => _f['barcode'] as String?;
  int get uses => (_f['uses'] as num?)?.toInt() ?? 0;
  Map<String, dynamic> get custom => _f['custom'] is Map ? Map<String, dynamic>.from(_f['custom'] as Map) : const {};

  /// Where the template came from: starter, user, off (Open Food Facts).
  String get source => _f['source'] as String? ?? (seed != null ? 'starter' : 'user');
}

final nrTemplatesProvider = Provider<List<NrTemplate>>((ref) {
  final rows = _rows(ref, NrKind.food);
  final edits = <String, TrackerRecord>{};
  final own = <TrackerRecord>[];
  for (final r in rows) {
    final b = r.str('builtin');
    if (b != null) {
      edits[b] = r;
    } else {
      own.add(r);
    }
  }
  return [
    for (final r in own) NrTemplate(key: r.id, record: r),
    for (final s in nrFoodSeeds) NrTemplate(key: s.key, seed: s, record: edits[s.key]),
  ];
});

final nrTemplateByKeyProvider = Provider<Map<String, NrTemplate>>(
  (ref) => {for (final t in ref.watch(nrTemplatesProvider)) t.key: t},
);

/// Template collections (food, drink or recipe), nestable by `parent`.
final nrCollectionsProvider = Provider<List<TrackerRecord>>((ref) => _rows(ref, NrKind.collection));

String nrCollectionScope(TrackerRecord c) => c.str('scope') ?? 'food';

// ── Drinks ───────────────────────────────────────────────────────────────────

/// A drink template: a starter drink (possibly customised) or the user's own.
class NrDrinkTpl {
  NrDrinkTpl({required this.key, this.seed, this.record});
  final String key;
  final NrDrinkSeed? seed;
  final TrackerRecord? record;

  Map<String, dynamic> get _f => record?.fields ?? const {};
  List<String> _ls(String k) => _f[k] is List
      ? [
          for (final x in _f[k] as List)
            if (x is String) x,
        ]
      : const [];

  bool get isStarter => seed != null;
  String get name => (record?.title.isNotEmpty ?? false) ? record!.title : (seed?.name ?? '');
  String get group => _f['group'] as String? ?? seed?.group ?? 'water';
  int get ml => (_f['ml'] as num?)?.toInt() ?? seed?.ml ?? 250;
  String get temp => _f['temp'] as String? ?? seed?.temp ?? 'cold';
  bool get hydrating => _f['hydrating'] is bool ? _f['hydrating'] as bool : (seed?.hydrating ?? true);
  bool get quick => _f['quick'] is bool
      ? _f['quick'] as bool
      : (seed != null && const {'water', 'hot_tea', 'coffee', 'sparkling'}.contains(seed!.key));
  bool get hidden => _f['hidden'] == true;
  bool get favorite => _f['favorite'] == true;
  int? get color => (_f['color'] as num?)?.toInt() == 0 ? null : (_f['color'] as num?)?.toInt();
  String? get ice => _f['ice'] as String?;
  String? get milk => _f['milk'] as String?;
  List<String> get toppings => _ls('toppings');
  String? get flavor => _f['flavor'] as String?;
  int? get caffeine => (_f['caffeine'] as num?)?.toInt();
  int? get price => (_f['price'] as num?)?.toInt();
  String? get brand => _f['brand'] as String?;
  String? get restaurant => _f['rest'] as String?;
  List<String> get members => _ls('members');
  String? get note => record?.body;
  String? get container => _f['container'] as String?;
}

final nrDrinkTplsProvider = Provider<List<NrDrinkTpl>>((ref) {
  final rows = _rows(ref, NrKind.beverage);
  final legacy = {
    for (final s in nrDrinkSeeds)
      if (s.legacy != null) s.legacy!: s.key,
  };
  final edits = <String, TrackerRecord>{};
  final own = <TrackerRecord>[];
  for (final r in rows) {
    final b = r.str('builtin');
    if (b != null) {
      edits[legacy[b] ?? b] = r;
    } else {
      own.add(r);
    }
  }
  return [
    for (final s in nrDrinkSeeds) NrDrinkTpl(key: s.key, seed: s, record: edits[s.key]),
    for (final r in own.reversed) NrDrinkTpl(key: r.id, record: r),
  ];
});

/// Looks a drink template up by key, accepting the ids drinks were logged
/// with before 0.64 ("tea", "juice"…).
NrDrinkTpl? nrDrinkTpl(List<NrDrinkTpl> all, String? key) {
  if (key == null) return null;
  final direct = all.where((d) => d.key == key).firstOrNull;
  if (direct != null) return direct;
  final seed = nrDrinkSeeds.where((s) => s.legacy == key).firstOrNull;
  return seed == null ? null : all.where((d) => d.key == seed.key).firstOrNull;
}

int nrDrinkMl(TrackerRecord r) => r.integer('ml') ?? 0;

/// Whether a logged drink counts towards hydration: its own flag, else its
/// template's, else yes.
bool nrDrinkHydrates(TrackerRecord r, List<NrDrinkTpl> tpls) {
  if (r.fields['hydrating'] is bool) return r.fields['hydrating'] as bool;
  return nrDrinkTpl(tpls, r.str('bev'))?.hydrating ?? true;
}

/// Hydrating ml per day.
Map<DateTime, int> nrHydrationByDay(List<TrackerRecord> drinks, List<NrDrinkTpl> tpls, {String? member}) {
  final out = <DateTime, int>{};
  for (final d in drinks) {
    if (!nrMatchesMember(d, member)) continue;
    if (!nrDrinkHydrates(d, tpls)) continue;
    final k = nrDay(nrWhen(d));
    out[k] = (out[k] ?? 0) + nrDrinkMl(d);
  }
  return out;
}

String nrVolume(int ml, String unit) => switch (unit) {
  'oz' => '${(ml / 29.5735).toStringAsFixed(ml >= 296 ? 0 : 1)} oz',
  'cups' => '${(ml / 240).toStringAsFixed(1)} cups',
  _ => ml >= 1000 ? '${(ml / 1000).toStringAsFixed(ml % 1000 == 0 ? 0 : 1)} L' : '$ml ml',
};

int nrToMl(double v, String unit) => switch (unit) {
  'oz' => (v * 29.5735).round(),
  'cups' => (v * 240).round(),
  _ => v.round(),
};

class NrContainer {
  NrContainer({
    required this.key,
    required this.name,
    required this.kind,
    required this.ml,
    this.record,
    this.color,
    this.drink,
  });
  final String key;
  final String name;
  final String kind;
  final int ml;
  final TrackerRecord? record;
  final int? color;

  /// Drink template it usually holds.
  final String? drink;
  bool get isStarter => record == null || record!.str('builtin') != null;
}

final nrContainersProvider = Provider<List<NrContainer>>((ref) {
  final rows = _rows(ref, NrKind.container);
  final edits = {
    for (final r in rows)
      if (r.str('builtin') != null) r.str('builtin')!: r,
  };
  NrContainer from(TrackerRecord r, {String? key, String? name, String? kind, int? ml}) => NrContainer(
    key: key ?? r.id,
    name: r.title.isNotEmpty ? r.title : (name ?? ''),
    kind: r.str('kind') ?? kind ?? 'glass',
    ml: r.integer('ml') ?? ml ?? 250,
    record: r,
    color: r.integer('color'),
    drink: r.str('drink'),
  );
  return [
    for (final r in rows.reversed)
      if (r.str('builtin') == null && !r.flag('hidden')) from(r),
    for (final (k, n, kind, ml) in nrContainerSeeds)
      if (edits[k]?.flag('hidden') != true)
        edits[k] == null
            ? NrContainer(key: k, name: n, kind: kind, ml: ml)
            : from(edits[k]!, key: k, name: n, kind: kind, ml: ml),
  ];
});

// ── Restaurants ─────────────────────────────────────────────────────────────

class NrRestaurant {
  NrRestaurant({required this.key, this.chain, this.record});
  final String key;
  final NrChain? chain;

  /// The user's own restaurant, or their notes/rating on a directory chain.
  final TrackerRecord? record;
  Map<String, dynamic> get _f => record?.fields ?? const {};

  bool get isChain => chain != null;
  String get name => (record?.title.isNotEmpty ?? false) ? record!.title : (chain?.name ?? '');
  String get kind => _f['kind'] as String? ?? chain?.kind ?? 'local';
  String get cuisine => _f['cuisine'] as String? ?? chain?.cuisine ?? 'other';
  List<String> get sections {
    final s = _f['sections'];
    if (s is List && s.isNotEmpty) {
      return [
        for (final x in s)
          if (x is String) x,
      ];
    }
    return chain?.sections ?? const ['entrees', 'sides', 'drinks', 'desserts', 'other'];
  }

  bool get favorite => _f['favorite'] == true;
  bool get hidden => _f['hidden'] == true;
  int? get rating => (_f['rating'] as num?)?.toInt();
  String? get notes => record?.body;
  String? get image => _f['image'] as String?;
  String? get location => _f['location'] as String?;
}

final nrRestaurantsProvider = Provider<List<NrRestaurant>>((ref) {
  final rows = _rows(ref, NrKind.restaurant);
  final over = <String, TrackerRecord>{};
  final own = <TrackerRecord>[];
  for (final r in rows) {
    final c = r.str('chain');
    if (c != null) {
      over[c] = r;
    } else {
      own.add(r);
    }
  }
  return [
    for (final r in own) NrRestaurant(key: r.id, record: r),
    for (final c in nrChains) NrRestaurant(key: c.key, chain: c, record: over[c.key]),
  ];
});

final nrRestaurantByKeyProvider = Provider<Map<String, NrRestaurant>>(
  (ref) => {for (final r in ref.watch(nrRestaurantsProvider)) r.key: r},
);

/// Menu items people have added, by restaurant key.
final nrMenuItemsProvider = Provider<Map<String, List<TrackerRecord>>>((ref) {
  final out = <String, List<TrackerRecord>>{};
  for (final r in _rows(ref, NrKind.menuItem)) {
    final k = r.str('rest');
    if (k != null) (out[k] ??= []).add(r);
  }
  for (final l in out.values) {
    l.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
  }
  return out;
});

/// Where a menu item's details came from.
abstract final class NrInfoSource {
  static const user = 'user';
  static const estimated = 'estimated';
  static const official = 'official';
}

/// A menu price is "possibly outdated" after this long.
const nrPriceStaleDays = 180;

bool nrPriceStale(TrackerRecord item, DateTime now) {
  final d = DateTime.tryParse(item.str('priceAsOf') ?? '');
  return d != null && now.difference(d).inDays > nrPriceStaleDays;
}

final nrSavedOrdersProvider = Provider<List<TrackerRecord>>((ref) => _rows(ref, NrKind.savedOrder));

/// Restaurant meals logged, newest first.
final nrOrderLogsProvider = Provider<List<TrackerRecord>>(
  (ref) => [
    for (final m in ref.watch(nrMealsProvider))
      if (m.str('rest') != null) m,
  ],
);

// ── Recipes, pantry, shopping, plans, profiles, journal ─────────────────────

final nrRecipesProvider = Provider<List<TrackerRecord>>((ref) => _rows(ref, NrKind.recipe));
final nrPantryProvider = Provider<List<TrackerRecord>>((ref) => _rows(ref, NrKind.pantry));
final nrShopListsProvider = Provider<List<TrackerRecord>>((ref) => _rows(ref, NrKind.shopList));
final nrShopItemsProvider = Provider<Map<String, List<TrackerRecord>>>((ref) {
  final out = <String, List<TrackerRecord>>{};
  for (final r in _rows(ref, NrKind.shopItem)) {
    if (r.parentId != null) (out[r.parentId!] ??= []).add(r);
  }
  for (final l in out.values) {
    l.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }
  return out;
});
final nrPlansProvider = Provider<List<TrackerRecord>>((ref) => _rows(ref, NrKind.plan));
final nrProfilesProvider = Provider<Map<String, TrackerRecord>>(
  (ref) => {
    for (final r in _rows(ref, NrKind.profile))
      if (r.memberId != null) r.memberId!: r,
  },
);
final nrJournalProvider = Provider<List<TrackerRecord>>((ref) => _rows(ref, NrKind.journal));

/// A recipe ingredient.
class NrIngredient {
  const NrIngredient({required this.name, this.qty, this.unit, this.price, this.note, this.optional = false});
  final String name;
  final double? qty;
  final String? unit;

  /// User-entered price for the amount used (cents).
  final int? price;
  final String? note;
  final bool optional;

  Map<String, Object?> toJson() => {
    'name': name,
    'qty': ?qty,
    'unit': ?unit,
    'price': ?price,
    'note': ?note,
    if (optional) 'optional': true,
  };

  static NrIngredient? fromJson(Object? v) {
    if (v is String) return NrIngredient(name: v);
    if (v is! Map || v['name'] is! String) return null;
    return NrIngredient(
      name: v['name'] as String,
      qty: (v['qty'] as num?)?.toDouble(),
      unit: v['unit'] as String?,
      price: (v['price'] as num?)?.toInt(),
      note: v['note'] as String?,
      optional: v['optional'] == true,
    );
  }

  String describe() {
    final q = qty == null ? '' : '${qty! % 1 == 0 ? qty!.toInt() : qty} ';
    final u = unit == null || unit!.isEmpty ? '' : '$unit ';
    return '$q$u$name'.trim();
  }
}

List<NrIngredient> nrRecipeIngredients(TrackerRecord r) => [
  for (final x in (r.fields['ingredients'] as List? ?? const [])) ?NrIngredient.fromJson(x),
];

/// A recipe step with an optional timer (seconds).
class NrStep {
  const NrStep(this.text, {this.timer});
  final String text;
  final int? timer;
  Map<String, Object?> toJson() => {'text': text, 'timer': ?timer};
  static NrStep? fromJson(Object? v) {
    if (v is String) return NrStep(v);
    if (v is! Map || v['text'] is! String) return null;
    return NrStep(v['text'] as String, timer: (v['timer'] as num?)?.toInt());
  }
}

List<NrStep> nrRecipeSteps(TrackerRecord r) => [
  for (final x in (r.fields['steps'] as List? ?? const [])) ?NrStep.fromJson(x),
];

/// Estimated cost of a recipe from the ingredient prices the user entered,
/// and how many ingredients had no price.
({int cents, int unpriced}) nrRecipeCost(TrackerRecord r) {
  var c = 0, u = 0;
  for (final i in nrRecipeIngredients(r)) {
    if (i.price == null) {
      if (!i.optional) u++;
    } else {
      c += i.price!;
    }
  }
  return (cents: c, unpriced: u);
}

String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9áéíóúñü ]'), '').trim();

/// Whether a pantry item looks like [ingredient] (loose name match).
bool nrPantryMatches(TrackerRecord pantryItem, String ingredient) {
  final a = _norm(pantryItem.title), b = _norm(ingredient);
  if (a.isEmpty || b.isEmpty) return false;
  if (a == b) return true;
  String sing(String s) => s.endsWith('es') && s.length > 4
      ? s.substring(0, s.length - 2)
      : (s.endsWith('s') ? s.substring(0, s.length - 1) : s);
  return sing(a) == sing(b) || a.contains(b) || b.contains(a);
}

/// Ingredients of [recipe] not found in the pantry (or with nothing left).
List<NrIngredient> nrMissingIngredients(TrackerRecord recipe, List<TrackerRecord> pantry) => [
  for (final i in nrRecipeIngredients(recipe))
    if (!i.optional && !pantry.any((p) => nrPantryMatches(p, i.name) && (p.number('qty') ?? 1) > 0)) i,
];

/// Pantry storage locations (key, en, es, icon).
const nrStorage = <(String, String, String, IconData)>[
  ('fridge', 'Refrigerator', 'Nevera', Icons.kitchen_outlined),
  ('freezer', 'Freezer', 'Congelador', Icons.ac_unit),
  ('cupboard', 'Cupboard', 'Alacena', Icons.door_sliding_outlined),
  ('counter', 'Counter', 'Encimera', Icons.countertops_outlined),
];

/// Days until a pantry item expires (negative once expired), or null.
int? nrDaysToExpiry(TrackerRecord p, DateTime now) {
  final d = DateTime.tryParse(p.str('expires') ?? '');
  return d == null ? null : nrDay(d).difference(nrDay(now)).inDays;
}

bool nrLowStock(TrackerRecord p) {
  final low = p.number('low');
  final q = p.number('qty');
  return low != null && q != null && q <= low;
}

/// Shopping item categories (key, en, es).
const nrShopCats = <(String, String, String)>[
  ('produce', 'Produce', 'Frutas y verduras'),
  ('bakery', 'Bakery', 'Panadería'),
  ('dairy', 'Dairy & eggs', 'Lácteos y huevos'),
  ('meat', 'Meat & fish', 'Carne y pescado'),
  ('pantry', 'Pantry staples', 'Despensa'),
  ('frozen', 'Frozen', 'Congelados'),
  ('drinks', 'Drinks', 'Bebidas'),
  ('snacks', 'Snacks', 'Snacks'),
  ('household', 'Household', 'Hogar'),
  ('other', 'Other', 'Otros'),
];

/// Plans whose date falls on [day] (recurring weekly plans repeat on their
/// weekday from their first date).
List<TrackerRecord> nrPlansOn(List<TrackerRecord> plans, DateTime day) {
  final d = nrDay(day);
  return [
    for (final p in plans)
      if (!p.flag('idea') && p.occurredAt != null)
        if (nrDay(p.occurredAt!) == d ||
            (p.str('recur') == 'weekly' &&
                !nrDay(p.occurredAt!).isAfter(d) &&
                p.occurredAt!.weekday == d.weekday &&
                !p.strings('skipped').contains(d.toIso8601String().substring(0, 10))))
          p,
  ];
}

// ── Spending (read from Finances: one ledger) ───────────────────────────────

/// Food-related transactions in Finances: linked to Nourish, or in the
/// dining / groceries categories (including anything imported or typed in
/// Finances directly). Nourish keeps no spending database of its own.
bool nrIsFoodTxn(TrackerRecord t, NrSettings s) {
  if (!isFinanceTxn(t)) return false;
  final type = txnType(t);
  if (type == TxnType.transfer || TxnType.goalOnly(type)) return false;
  if (t.str(NrTxnField.ref) != null) return true;
  final c = t.str(FinField.category);
  return c == 'dining' || c == 'groceries' || c == s.finCategory || c == s.finGroceryCategory;
}

/// Net food spending (expenses minus refunds/reimbursements) by kind.
class NrSpend {
  int dining = 0, groceries = 0, drinks = 0, delivery = 0, refunds = 0;
  int get total => dining + groceries + drinks - refunds;
  final byMerchant = <String, int>{};
  final byMember = <String, int>{};
  final byCategory = <String, int>{};
  int count = 0;
}

NrSpend nrSpending(Iterable<TrackerRecord> txns, (DateTime, DateTime) range, NrSettings s) {
  final out = NrSpend();
  for (final t in txns) {
    if (!nrIsFoodTxn(t, s)) continue;
    final d = t.occurredAt ?? t.createdAt;
    if (d.isBefore(range.$1) || !d.isBefore(range.$2)) continue;
    final a = t.amount ?? 0;
    final type = txnType(t);
    if (TxnType.inflow(type)) {
      out.refunds += a;
      continue;
    }
    out.count++;
    final cat = t.str(FinField.category) ?? 'dining';
    out.byCategory[cat] = (out.byCategory[cat] ?? 0) + a;
    if (t.str(NrTxnField.kind) == NrKind.drink) {
      out.drinks += a;
    } else if (cat == 'groceries' || cat == s.finGroceryCategory || t.str(NrTxnField.kind) == NrKind.shopList) {
      out.groceries += a;
    } else {
      out.dining += a;
    }
    final m = t.str(FinField.merchant) ?? t.title;
    if (m.isNotEmpty) out.byMerchant[m] = (out.byMerchant[m] ?? 0) + a;
    if (t.memberId != null) out.byMember[t.memberId!] = (out.byMember[t.memberId!] ?? 0) + a;
  }
  return out;
}

final nrFoodTxnsProvider = Provider<List<TrackerRecord>>((ref) {
  final s = ref.watch(nrSettingsProvider);
  return [
    for (final t in ref.watch(financeTxnsProvider))
      if (nrIsFoodTxn(t, s)) t,
  ];
});

// ── Insights (descriptive only) ─────────────────────────────────────────────

/// Most-logged meal names in [meals] (top [n]).
List<(String, int)> nrTopFoods(Iterable<TrackerRecord> meals, {int n = 8}) {
  final c = <String, int>{};
  final shown = <String, String>{};
  for (final m in meals) {
    final k = m.title.trim().toLowerCase();
    if (k.isEmpty) continue;
    c[k] = (c[k] ?? 0) + 1;
    shown.putIfAbsent(k, () => m.title.trim());
  }
  final l = c.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  return [for (final e in l.take(n)) (shown[e.key]!, e.value)];
}

/// Meals rated most enjoyable (enjoy ≥ 4), by name.
List<(String, double, int)> nrMostEnjoyed(Iterable<TrackerRecord> meals, {int n = 6}) {
  final sum = <String, int>{}, cnt = <String, int>{}, shown = <String, String>{};
  for (final m in meals) {
    final e = m.integer('enjoy');
    if (e == null) continue;
    final k = m.title.trim().toLowerCase();
    if (k.isEmpty) continue;
    sum[k] = (sum[k] ?? 0) + e;
    cnt[k] = (cnt[k] ?? 0) + 1;
    shown.putIfAbsent(k, () => m.title.trim());
  }
  final l = [for (final k in sum.keys) (shown[k]!, sum[k]! / cnt[k]!, cnt[k]!)]
    ..removeWhere((x) => x.$2 < 4)
    ..sort((a, b) => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : b.$3.compareTo(a.$3));
  return l.take(n).toList();
}

/// Distinct foods per week over the last [weeks] (variety, never judged).
List<int> nrVarietyByWeek(Iterable<TrackerRecord> meals, DateTime now, {int weeks = 8}) {
  final start = nrDay(now).subtract(Duration(days: now.weekday - 1 + 7 * (weeks - 1)));
  final sets = List.generate(weeks, (_) => <String>{});
  for (final m in meals) {
    final d = nrDay(nrWhen(m));
    if (d.isBefore(start)) continue;
    final w = d.difference(start).inDays ~/ 7;
    if (w < 0 || w >= weeks) continue;
    final k = m.title.trim().toLowerCase();
    if (k.isNotEmpty) sets[w].add(k);
  }
  return [for (final s in sets) s.length];
}

/// Cuisines logged (from templates, restaurants or the meal's own tag).
Map<String, int> nrCuisineCounts(
  Iterable<TrackerRecord> meals,
  Map<String, NrTemplate> templates,
  Map<String, NrRestaurant> restaurants,
) {
  final out = <String, int>{};
  for (final m in meals) {
    final c = m.str('cuisine') ?? templates[m.str('tpl')]?.cuisine ?? restaurants[m.str('rest')]?.cuisine;
    if (c == null || c == 'other') continue;
    out[c] = (out[c] ?? 0) + 1;
  }
  return out;
}

String nrCuisineName(BuildContext c, String key) {
  final x = nrCuisines.where((e) => e.$1 == key).firstOrNull;
  return x == null ? key : nrL(c, x.$2, x.$3);
}

String nrAllergenName(BuildContext c, String key) {
  final x = nrAllergens.where((e) => e.$1 == key).firstOrNull;
  return x == null ? key : nrL(c, x.$2, x.$3);
}

String nrDietName(BuildContext c, String key) {
  final x = nrDietTags.where((e) => e.$1 == key).firstOrNull;
  return x == null ? key : nrL(c, x.$2, x.$3);
}

String nrSectionName(BuildContext c, String key) {
  final x = nrMenuSections.where((e) => e.$1 == key).firstOrNull;
  return x == null ? key : nrL(c, x.$2, x.$3);
}

/// Nutrients users may record (key, en, es, unit). Energy is listed but
/// hidden in gentle mode.
const nrNutrients = <(String, String, String, String)>[
  ('kcal', 'Energy', 'Energía', 'kcal'),
  ('protein', 'Protein', 'Proteína', 'g'),
  ('carbs', 'Carbohydrates', 'Carbohidratos', 'g'),
  ('fat', 'Fat', 'Grasa', 'g'),
  ('fiber', 'Fibre', 'Fibra', 'g'),
  ('sugar', 'Sugars', 'Azúcares', 'g'),
  ('sodium', 'Sodium', 'Sodio', 'mg'),
  ('calcium', 'Calcium', 'Calcio', 'mg'),
  ('iron', 'Iron', 'Hierro', 'mg'),
  ('potassium', 'Potassium', 'Potasio', 'mg'),
  ('vitc', 'Vitamin C', 'Vitamina C', 'mg'),
  ('vitd', 'Vitamin D', 'Vitamina D', 'µg'),
  ('caffeine', 'Caffeine', 'Cafeína', 'mg'),
];

/// Sum of known values for [key] across [records], and how many had it.
({num sum, int known, int total}) nrNutrientSum(Iterable<TrackerRecord> records, String key) {
  num s = 0;
  var k = 0, t = 0;
  for (final r in records) {
    t++;
    final v = nrNutrition(r)[key];
    if (v != null) {
      s += v;
      k++;
    }
  }
  return (sum: s, known: k, total: t);
}

/// Accounts that can pay for things, in Finances order.
List<TrackerRecord> nrPayAccounts(List<TrackerRecord> accounts) => [
  for (final a in accounts)
    if (!isArchived(a) && a.str(FinField.accountType) != 'investment') a,
];
