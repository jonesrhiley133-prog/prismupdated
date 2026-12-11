import 'dart:convert';

import 'package:freezed_annotation/freezed_annotation.dart';

part 'tracker_record.freezed.dart';
part 'tracker_record.g.dart';

/// See `TrackerRecords` for the meaning of each field.
@freezed
abstract class TrackerRecord with _$TrackerRecord {
  const TrackerRecord._();

  const factory TrackerRecord({
    required String id,
    required String kind,
    String? parentId,
    @Default('') String title,
    String? body,
    String? data,
    @Default(<String>[]) List<String> tags,
    DateTime? occurredAt,
    DateTime? endedAt,
    int? amount,
    String? memberId,
    @Default(false) bool isPrivate,
    @Default(false) bool isPinned,
    @Default(0) int sortOrder,
    required DateTime createdAt,
    required DateTime modifiedAt,
  }) = _TrackerRecord;

  factory TrackerRecord.fromJson(Map<String, dynamic> json) =>
      _$TrackerRecordFromJson(json);

  /// Decoded [data], parsed once per record. Feature code reads many keys
  /// per record (often inside sorts), and decoding the JSON on every read
  /// kept the main isolate busy for minutes after launch.
  static final _decoded = Expando<Map<String, dynamic>>('trackerFields');

  Map<String, dynamic> get _parsed {
    final cached = _decoded[this];
    if (cached != null) return cached;
    final d = data;
    Map<String, dynamic> out = const {};
    if (d != null && d.isNotEmpty) {
      try {
        final v = jsonDecode(d);
        if (v is Map<String, dynamic>) out = v;
      } on FormatException {
        // Unreadable data reads as empty.
      }
    }
    _decoded[this] = out;
    return out;
  }

  /// [data] decoded; an empty map when absent or unreadable. A fresh
  /// top-level copy each time, so callers may change it freely.
  Map<String, dynamic> get fields => Map<String, dynamic>.of(_parsed);

  String? str(String key) {
    final v = _parsed[key];
    return v is String && v.isNotEmpty ? v : null;
  }

  int? integer(String key) {
    final v = _parsed[key];
    return v is int ? v : (v is num ? v.round() : null);
  }

  double? number(String key) {
    final v = _parsed[key];
    return v is num ? v.toDouble() : null;
  }

  bool flag(String key) => _parsed[key] == true;

  /// Whether [data] has a non-null value for [key] (without copying it).
  bool fieldsContain(String key) => _parsed[key] != null;

  List<String> strings(String key) {
    final v = _parsed[key];
    return v is List
        ? [
            for (final x in v)
              if (x is String) x,
          ]
        : const [];
  }

  /// Returns a copy with [changes] merged into [data] (null values remove a
  /// key).
  /// Returns a copy whose fields are exactly [fields]: keys missing from
  /// [fields] are removed. Use this when [fields] is a whole object's JSON
  /// that leaves out default values, so a value switched back to its
  /// default isn't kept from before.
  TrackerRecord replacingFields(Map<String, Object?> fields) => withFields({
    for (final k in this.fields.keys)
      if (!fields.containsKey(k)) k: null,
    ...fields,
  });

  TrackerRecord withFields(Map<String, Object?> changes) {
    final next = Map<String, dynamic>.of(fields);
    changes.forEach((k, v) => v == null ? next.remove(k) : next[k] = v);
    return copyWith(data: next.isEmpty ? null : jsonEncode(next));
  }
}
