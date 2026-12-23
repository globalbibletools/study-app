import 'dart:async';

import 'package:gbt/common/reference.dart';
import 'package:gbt/services/settings/user_settings.dart';

/// Minimal [UserSettings] double for view-model tests: only the reading
/// position and current Bible persistence API is needed, and it records
/// writes so tests can assert on dedupe behaviour.
class FakeUserSettings extends UserSettings {
  FakeUserSettings({
    int bookId = 1,
    int chapter = 1,
    int verse = 1,
    String currentBible = UserSettings.defaultCurrentBible,
  }) : _reference = Reference(bookId: bookId, chapter: chapter, verse: verse),
       _currentBible = currentBible;

  Reference _reference;

  int saveCalls = 0;

  @override
  Reference get currentReference => _reference;

  @override
  Future<void> setCurrentReference(Reference ref) async {
    _reference = ref;
    saveCalls++;
  }

  String _currentBible;
  final _changes = StreamController<SettingsChange>.broadcast();

  @override
  String get currentBible => _currentBible;

  @override
  Stream<SettingsChange> get changes => _changes.stream;

  @override
  Future<void> setCurrentBible(String bibleId) async {
    if (_currentBible == bibleId) return;
    _currentBible = bibleId;
    _changes.add(SettingsChange(UserSettings.currentBibleKey, bibleId));
  }

  @override
  Future<void> clearCurrentBible() async {
    await setCurrentBible(UserSettings.defaultCurrentBible);
  }
}
