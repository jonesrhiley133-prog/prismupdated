import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/domain/models/tracker_record.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_capsule_handover.dart';
import 'package:prism_plurality/features/chat/chat_plus/chat_schedule_data.dart';
import 'package:prism_plurality/features/cozy/letter_studio.dart';

ScheduledMessage _s(Map<String, Object?> f, {String? body = 'Hi'}) =>
    ScheduledMessage(
      TrackerRecord(
        id: 's',
        kind: ChatScheduleKind.scheduled,
        title: '',
        body: body,
        memberId: 'ari',
        createdAt: DateTime(2026, 3, 1),
        modifiedAt: DateTime(2026, 3, 1),
      ).withFields({
        'conv': 'c',
        'status': 'pending',
        'since': DateTime(2026, 3, 1, 8).toIso8601String(),
        ...f,
      }),
    );

void main() {
  const none = ScheduleContext();
  final now = DateTime(2026, 3, 4, 12); // a Wednesday

  group('nextDue', () {
    test('one-off date is due once, then never again', () {
      final at = DateTime(2026, 3, 4, 11);
      final s = _s({'trig': 'at', 'at': at.toIso8601String()});
      expect(nextDue(s, now, none), at);
      expect(isDue(s, now, none), isTrue);
      final sent = _s({
        'trig': 'at',
        'at': at.toIso8601String(),
        'last': now.toIso8601String(),
      });
      expect(nextDue(sent, now, none), isNull);
    });

    test('future one-off is not due yet', () {
      final s = _s({
        'trig': 'at',
        'at': DateTime(2026, 3, 5).toIso8601String(),
      });
      expect(isDue(s, now, none), isFalse);
    });

    test('canceled and manual never fire on their own', () {
      final at = DateTime(2026, 3, 4, 11).toIso8601String();
      expect(
        isDue(_s({'trig': 'at', 'at': at, 'status': 'canceled'}), now, none),
        isFalse,
      );
      expect(nextDue(_s({'trig': 'manual'}), now, none), isNull);
    });

    test('weekly picks the next chosen weekday at the time', () {
      // Mon(1) and Fri(5) at 09:30, last sent Monday.
      final s = _s({
        'trig': 'weekly',
        'days': [1, 5],
        'at': DateTime(2026, 3, 1, 9, 30).toIso8601String(),
        'last': DateTime(2026, 3, 2, 9, 30).toIso8601String(),
      });
      expect(nextDue(s, now, none), DateTime(2026, 3, 6, 9, 30));
    });

    test('missed weekly occurrences are delivered once', () {
      // Last sent a week ago; two Mondays/Fridays missed → one due now,
      // and after sending, the next is in the future.
      final s = _s({
        'trig': 'weekly',
        'days': [1, 5],
        'at': DateTime(2026, 2, 1, 9).toIso8601String(),
        'last': DateTime(2026, 2, 23, 9).toIso8601String(),
      });
      expect(isDue(s, now, none), isTrue);
      final after = _s({
        'trig': 'weekly',
        'days': [1, 5],
        'at': DateTime(2026, 2, 1, 9).toIso8601String(),
        'last': now.toIso8601String(),
      });
      expect(nextDue(after, now, none), DateTime(2026, 3, 6, 9));
    });

    test('monthly on the 31st falls back to the last day', () {
      final s = _s({
        'trig': 'monthly',
        'at': DateTime(2026, 1, 31, 10).toIso8601String(),
        'last': DateTime(2026, 1, 31, 10).toIso8601String(),
      });
      expect(nextDue(s, now, none), DateTime(2026, 2, 28, 10));
    });

    test('birthday uses the profile date, Feb 29 → Feb 28', () {
      final s = _s({
        'trig': 'birthday',
        'member': 'kit',
        'at': DateTime(2026, 1, 1, 8).toIso8601String(),
      });
      final ctx = ScheduleContext(birthdays: {'kit': DateTime(2004, 2, 29)});
      expect(nextDue(s, now, ctx), DateTime(2027, 2, 28, 8));
      expect(nextDue(s, now, none), isNull);
    });

    test('calendar event fires at its start', () {
      final s = _s({'trig': 'event', 'event': 'e1'});
      final ctx = ScheduleContext(events: {'e1': DateTime(2026, 3, 4, 11)});
      expect(isDue(s, now, ctx), isTrue);
    });

    test('front triggers wait for a front recorded after scheduling', () {
      final any = _s({'trig': 'frontAny'});
      final kit = _s({'trig': 'frontMember', 'member': 'kit'});
      final older = ScheduleContext(
        frontStarts: {'kit': DateTime(2026, 3, 1, 7)},
      );
      expect(nextDue(any, now, older), isNull);
      expect(nextDue(kit, now, older), isNull);
      final fresh = ScheduleContext(
        frontStarts: {'kit': DateTime(2026, 3, 4, 10), 'ari': DateTime(2026)},
      );
      expect(nextDue(kit, now, fresh), DateTime(2026, 3, 4, 10));
      expect(nextDue(any, now, fresh), DateTime(2026, 3, 4, 10));
      final other = ScheduleContext(
        frontStarts: {'ari': DateTime(2026, 3, 4, 10)},
      );
      expect(nextDue(kit, now, other), isNull);
    });
  });

  group('handover', () {
    final d = <String, dynamic>{
      'items': [
        {'id': 'a', 'text': 'Water', 'state': 'open'},
        {'id': 'b', 'text': 'Meds', 'state': 'open'},
      ],
    };

    test('item state records who and when, and logs history', () {
      final next = setHandoverItem(
        d,
        'b',
        HandoverState.attention,
        'kit',
        note: 'Ran out',
      );
      final b = (next['items'] as List).last as Map;
      expect(b['state'], 'attention');
      expect(b['by'], 'kit');
      expect(b['note'], 'Ran out');
      expect(b['at'], isNotNull);
      final h = next['history'] as List;
      expect(h.single['action'], 'attention');
      expect(h.single['detail'], 'Meds');
      final counts = handoverCounts(next);
      expect(counts[HandoverState.attention], 1);
      expect(counts[HandoverState.open], 1);
    });

    test('every template has a name in both languages', () {
      for (final t in handoverTemplates) {
        expect(t.en, isNotEmpty);
        expect(t.es, isNotEmpty);
        expect(t.itemsEn.length, t.itemsEs.length);
      }
    });
  });

  group('time capsule', () {
    test('locked until openAt, then opened per person', () {
      final d = {
        'openAt': DateTime(2026, 3, 5).toIso8601String(),
        'opened': [
          {'by': 'ari'},
        ],
      };
      expect(capsuleLocked(d, DateTime(2026, 3, 4)), isTrue);
      expect(capsuleLocked(d, DateTime(2026, 3, 5, 1)), isFalse);
      expect(capsuleLocked(const {}, DateTime(2026)), isTrue);
      expect(capsuleOpenedBy(d, 'ari'), isTrue);
      expect(capsuleOpenedBy(d, 'kit'), isFalse);
    });
  });

  group('letter design', () {
    test('old letters map their stationery to a paper', () {
      final old = LetterDesign.fromFields({'stationery': 'leafy'});
      expect(paperById(old.paper).id, 'vines');
      expect(old.stamp, isNull);
      expect(paperById('nonsense').id, letterPapers.first.id);
    });

    test('design round-trips through fields', () {
      const d = LetterDesign(
        paper: 'kraft',
        font: 'g:Caveat',
        stamp: 'heart',
        envelope: 'sage',
      );
      final back = LetterDesign.fromFields(d.toFields());
      expect(back.paper, 'kraft');
      expect(back.font, 'g:Caveat');
      expect(back.stamp, 'heart');
      expect(back.envelope, 'sage');
    });

    test('templates use papers and stamps that exist', () {
      expect(letterTemplates.length, greaterThanOrEqualTo(30));
      for (final t in letterTemplates) {
        expect(letterPapers.any((p) => p.id == t.paper), isTrue, reason: t.id);
        if (t.stamp != null && t.stamp != 'none') {
          expect(stampById(t.stamp)?.$1, t.stamp, reason: t.id);
        }
      }
    });
  });
}
