import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_data.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_insights.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_log.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_off.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_planner.dart';
import 'package:prism_plurality/features/nutrition/nr/nr_recipes.dart';

TrackerRecord _rec(String id, String kind, String title, DateTime at, [Map<String, Object?> f = const {}]) =>
    TrackerRecord(
      id: id,
      kind: kind,
      title: title,
      body: '',
      occurredAt: at,
      data: jsonEncode(f),
      createdAt: at,
      modifiedAt: at,
    );

void main() {
  group('quick text', () {
    final day = DateTime(2026, 5, 4);
    test('reads price, time and meal', () {
      final r = nrParseQuickText('Chicken burrito for lunch at 1:30pm \$12.49', day);
      expect(r.title, 'Chicken burrito');
      expect(r.cat, 'lunch');
      expect(r.at, DateTime(2026, 5, 4, 13, 30));
      expect(r.cents, 1249);
    });
    test('plain text stays as the title', () {
      final r = nrParseQuickText('toast with jam', day);
      expect(r.title, 'toast with jam');
      expect(r.cents, isNull);
      expect(r.at, isNull);
      expect(r.cat, isNull);
    });
  });

  group('recipe import', () {
    test('reads JSON-LD inside @graph', () {
      const html = '''
<html><head><script type="application/ld+json">
{"@context":"https://schema.org","@graph":[{"@type":"WebPage"},{"@type":"Recipe","name":"Lentil soup",
"recipeIngredient":["1 1/2 cups red lentils","2 carrots, diced","½ tsp cumin"],
"recipeInstructions":[{"@type":"HowToStep","text":"Rinse the lentils."},{"@type":"HowToStep","text":"Simmer 25 minutes."}],
"prepTime":"PT10M","cookTime":"PT1H5M","recipeYield":["4","4 bowls"],"recipeCuisine":"Turkish"}]}
</script></head></html>''';
      final r = nrParseRecipeHtml(html)!;
      expect(r.name, 'Lentil soup');
      expect(r.ingredients, hasLength(3));
      expect(r.ingredients.first.qty, 1.5);
      expect(r.ingredients.first.name, contains('lentils'));
      expect(r.steps, hasLength(2));
      expect(r.prepMin, 10);
      expect(r.cookMin, 65);
      expect(r.servings, '4');
      expect(r.cuisine, 'Turkish');
    });
    test('no recipe data gives null', () {
      expect(nrParseRecipeHtml('<html><body>Hi</body></html>'), isNull);
    });
    test('ISO durations', () {
      expect(nrIsoMinutes('PT45M'), 45);
      expect(nrIsoMinutes('PT2H'), 120);
      expect(nrIsoMinutes(null), isNull);
    });
  });

  group('Open Food Facts', () {
    test('keeps only listed nutrients and converts units', () {
      final p = nrOffParse({
        'product_name': 'Oat drink',
        'brands': 'Brand',
        'serving_size': '250 ml',
        'allergens_tags': ['en:gluten'],
        'nutriments': {'energy-kcal_serving': 120, 'proteins_serving': 3, 'sodium_serving': 0.1},
      }, '123')!;
      expect(p.nutrition['kcal'], 120);
      expect(p.nutrition['protein'], 3);
      expect(p.nutrition['sodium'], closeTo(100, 0.001));
      expect(p.nutrition.containsKey('fat'), isFalse, reason: 'unknown values are never zero');
      expect(p.allergens, contains('gluten'));
      expect(p.basis, 'serving');
    });
    test('product without a name is skipped', () {
      expect(nrOffParse({'nutriments': {}}, '1'), isNull);
    });
  });

  group('insights', () {
    final now = DateTime(2026, 5, 20, 12);
    final meals = [
      _rec('a', NrKind.meal, 'Pho', DateTime(2026, 3, 1, 19), {'enjoy': 5}),
      _rec('b', NrKind.meal, 'Pho', DateTime(2026, 5, 18, 19), {'enjoy': 4}),
      _rec('c', NrKind.meal, 'Arepa', DateTime(2026, 5, 19, 8), {'enjoy': 3}),
      _rec('d', NrKind.meal, 'pho ', DateTime(2026, 5, 19, 20)),
    ];
    test('top foods ignore case and spacing', () {
      expect(nrTopFoods(meals).first, ('Pho', 3));
    });
    test('new foods only counts first-ever logs', () {
      expect(nrNewFoods(meals, nrRangeStart('week', now)), ['Arepa']);
    });
    test('most enjoyed keeps averages of 4 or more', () {
      final e = nrMostEnjoyed(meals);
      expect(e.map((x) => x.$1), ['Pho']);
      expect(e.first.$2, 4.5);
    });
    test('variety counts distinct foods per week', () {
      final v = nrVarietyByWeek(meals, now, weeks: 2);
      expect(v.last, 2);
    });
    test('nutrient sums leave unknown values out', () {
      final r = nrNutrientSum([
        _rec('x', NrKind.meal, 'A', now, {
          'n': {'protein': 10},
        }),
        _rec('y', NrKind.meal, 'B', now),
      ], 'protein');
      expect(r.sum, 10);
      expect(r.known, 1);
      expect(r.total, 2);
    });
  });

  group('planner', () {
    final monday = DateTime(2026, 5, 4, 18);
    final plan = _rec('p', NrKind.plan, 'Taco night', monday, {'recur': 'weekly'});
    test('weekly plans repeat on their weekday', () {
      expect(nrPlansOn([plan], DateTime(2026, 5, 11)), hasLength(1));
      expect(nrPlansOn([plan], DateTime(2026, 5, 12)), isEmpty);
      expect(nrPlansOn([plan], DateTime(2026, 4, 27)), isEmpty, reason: 'not before it starts');
    });
    test('skipping one week keeps the rest', () {
      final skipped = plan.withFields({
        'skipped': ['2026-05-11'],
      });
      expect(nrPlanSkipped(skipped, DateTime(2026, 5, 11)), isTrue);
      expect(nrPlanSkipped(skipped, DateTime(2026, 5, 18)), isFalse);
    });
    test('ideas never land on a day', () {
      final idea = _rec('i', NrKind.plan, 'Try ramen', monday, {'idea': true});
      expect(nrPlansOn([idea], monday), isEmpty);
    });
  });

  group('settings defaults', () {
    const s = NrSettings(null);
    test('safe, gentle-friendly defaults', () {
      expect(s.finMode, NrFinMode.ask);
      expect(s.onlineLookup, isFalse);
      expect(s.pantryDeduct, isFalse);
      expect(s.finHomemade, isFalse);
      expect(s.gentle, isFalse);
      expect(s.visibleTabs.first, 'today');
      expect(s.visibleTabs, hasLength(nrTabs.length));
      expect(s.layout, 'timeline');
    });
    test('gentle mode hides energy', () {
      final g = NrSettings(_rec('s', NrKind.settings, '', DateTime(2026), {'gentle': true}));
      expect(g.showEnergy, isFalse);
    });
    test('today can never be hidden', () {
      final h = NrSettings(
        _rec('s', NrKind.settings, '', DateTime(2026), {
          'hiddenTabs': ['today', 'pantry'],
        }),
      );
      expect(h.visibleTabs, contains('today'));
      expect(h.visibleTabs, isNot(contains('pantry')));
    });
  });

  group('volumes', () {
    test('round trips between units', () {
      expect(nrToMl(8, 'oz'), 237);
      expect(nrVolume(1500, 'ml'), '1.5 L');
      expect(nrVolume(240, 'cups'), '1.0 cups');
    });
  });

  group('dashboard goals and references', () {
    test('default goals are gentle and need no numbers', () {
      const s = NrSettings(null);
      expect(s.goals.map((g) => g.type), ['enjoy', 'variety']);
      expect(s.refs, isEmpty);
      final w = NrSettings(_rec('s', NrKind.settings, '', DateTime(2026), {'goalMl': 2000}));
      expect(w.goals.first.type, 'water');
    });

    test('references and nutrient goals disappear in gentle mode', () {
      final fields = {
        'refs': {
          'protein': {'min': 70, 'max': 120},
        },
        'goals': [
          {'id': 'a', 'type': 'nutrient', 'key': 'protein', 'min': 70},
          {'id': 'b', 'type': 'manual', 'label': 'Lunch outside'},
        ],
      };
      final on = NrSettings(_rec('s', NrKind.settings, '', DateTime(2026), fields));
      expect(on.refs['protein'], (70, 120));
      expect(on.goals.length, 2);
      final gentle = NrSettings(_rec('s', NrKind.settings, '', DateTime(2026), {...fields, 'gentle': true}));
      expect(gentle.refs, isEmpty);
      expect(gentle.goals.map((g) => g.id), ['b']);
    });

    test('goal JSON round-trips', () {
      const g = NrGoal('x', 'variety', n: 4);
      expect(NrGoal.fromJson(g.toJson())?.n, 4);
      expect(NrGoal.fromJson({'type': 'water'}), isNull);
    });

    test('new sections slot in next to their neighbours in a saved order', () {
      final s = NrSettings(
        _rec('s', NrKind.settings, '', DateTime(2026), {
          'sections': ['journal', 'quick', 'hydration', 'timeline'],
        }),
      );
      final o = s.sectionOrder;
      expect(o.first, 'banner');
      expect(o.indexOf('nutrition'), o.indexOf('timeline') + 1);
      expect(o.toSet().length, nrTodaySections.length);
    });
  });
}
