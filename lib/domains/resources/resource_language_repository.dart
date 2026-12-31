import 'package:drift/drift.dart';
import 'package:gbt/domains/resources/resource_database.dart';
import 'package:gbt/domains/resources/resource_language.dart';

class ResourceLanguageRepository {
  ResourceLanguageRepository(
    this._database, {
    required void Function() ensureNotClosed,
  }) : _ensureNotClosed = ensureNotClosed;

  final ResourceDatabase _database;
  final void Function() _ensureNotClosed;

  Future<void> replaceLanguagesFromManifest(
    List<ResourceLanguage> languages,
  ) async {
    _ensureNotClosed();
    final table = _database.languageTable;
    await _database.batch((batch) {
      if (languages.isEmpty) {
        batch.deleteAll(table);
      } else {
        final codes = languages.map((language) => language.code).toList();
        batch.deleteWhere(table, (l) => l.code.isNotIn(codes));
      }

      for (final language in languages) {
        final companion = LanguageTableCompanion(
          code: Value(language.code),
          name: Value(language.name),
          textDirection: Value(language.textDirection.name),
        );
        batch.insert(table, companion, mode: InsertMode.insertOrIgnore);
        batch.update(
          table,
          LanguageTableCompanion(
            name: Value(language.name),
            textDirection: Value(language.textDirection.name),
          ),
          where: (l) => l.code.equals(language.code),
        );
      }
    });
  }
}
