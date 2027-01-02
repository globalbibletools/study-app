import 'package:drift/drift.dart';

List<Map<String, Object?>> parseBackupRows(Object? rows, String table) {
  if (rows is! List) {
    throw FormatException('Backup table payload for $table is invalid.');
  }

  return rows.map((row) {
    if (row is! Map) {
      throw FormatException('Backup row payload for $table is invalid.');
    }
    return Map<String, Object?>.from(row);
  }).toList();
}

Map<String, Object?> pickBackupColumns(
  Map<String, Object?> row,
  Iterable<String> columns,
) {
  return {
    for (final column in columns)
      if (row.containsKey(column)) column: row[column],
  };
}

Value<int> backupRequiredInt(Map<String, Object?> row, String key) {
  return Value(backupIntOf(row[key])!);
}

Value<int> backupOptionalInt(Map<String, Object?> row, String key) {
  if (!row.containsKey(key) || row[key] == null) return const Value.absent();
  return Value(backupIntOf(row[key])!);
}

Value<String> backupRequiredText(Map<String, Object?> row, String key) {
  return Value(backupTextOf(row[key])!);
}

Value<String?> backupOptionalText(Map<String, Object?> row, String key) {
  if (!row.containsKey(key)) return const Value.absent();
  return Value(backupTextOf(row[key]));
}

int? backupIntOf(Object? value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}

String? backupTextOf(Object? value) {
  return value?.toString();
}
