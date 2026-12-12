import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:prism_plurality/features/notes/studio/note_card_art.dart';
import 'package:prism_plurality/features/notes/studio/notes_studio_data.dart';

void main() {
  test('there are at least 100 presets, with unique ids, in every category', () {
    expect(noteArtPresets.length, greaterThanOrEqualTo(100));
    expect(noteArtPresets.map((p) => p.id).toSet().length, noteArtPresets.length);
    for (final c in NoteArtCategory.values) {
      expect(noteArtPresets.where((p) => p.category == c), isNotEmpty, reason: c);
    }
    for (final p in noteArtPresets) {
      expect(noteArtPreset(p.id), same(p));
      for (final m in p.motifs) {
        expect(noteArtMotifs, contains(m), reason: '${p.id} uses $m');
      }
    }
    expect(noteArtPreset('missing'), isNull);
  });

  test('every motif paints at full and low detail without throwing', () {
    for (final m in noteArtMotifs) {
      for (final detail in const [1.0, 0.2]) {
        final rec = ui.PictureRecorder();
        NoteArtPainter(motifs: [m], ink: Colors.teal, detail: detail).paint(Canvas(rec), const Size(180, 220));
        rec.endRecording().dispose();
      }
    }
  });

  test('a card look round-trips through json and clamps bad values', () {
    const look = CardLook(preset: 'p1', adaptive: true, color: 0xFF112233, imageX: 0.5, opacity: 0.6, radius: 12, accent: 0xFF445566, decorations: false);
    expect(CardLook.fromJson(look.toJson()), look);
    expect(const CardLook().isEmpty, isTrue);
    final wild = CardLook.fromJson({'o': 9, 'ix': -4, 'r': 100});
    expect(wild.opacity, 1);
    expect(wild.imageX, -1);
    expect(wild.radius, 32);
    expect(CardLook.fromJson('nonsense'), const CardLook());
  });

  test('categories map to places and back', () {
    for (final c in NoteCategory.values) {
      if (NoteCategory.browsers.contains(c)) continue;
      expect(NoteCategory.ofPlace(NoteCategory.placeOf(c)), c, reason: c);
    }
    expect(NoteCategory.defaults.first, NoteCategory.all);
  });
}
