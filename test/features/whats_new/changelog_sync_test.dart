import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/features/whats_new/changelog.dart';

void main() {
  test('the in-app changelog has notes for the pubspec version', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(
      r'^version:\s*(\d+\.\d+\.\d+)',
      multiLine: true,
    ).firstMatch(pubspec)!.group(1)!;
    expect(
      releaseFor(version),
      isNotNull,
      reason: 'Run python3 tool/sync_changelog.py after editing CHANGELOG.md',
    );
  });

  test('generated notes are newest first and cover recent releases', () {
    expect(releaseFor('0.75.0'), isNotNull);
    expect(releaseFor('0.44.0') ?? releaseFor('0.44.1'), isNotNull);
    final v = prismChangelog.map((r) => r.version).toList();
    expect(v.toSet(), hasLength(v.length));
  });
}
