import 'package:flutter/foundation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/data/settings_repository.dart';

/// Minimal [SettingsRepository] double for view-model tests: only the reading
/// position and current Bible persistence API is needed, and it records
/// writes so tests can assert on dedupe behaviour.
class FakeUserSettings extends SettingsRepository {
  FakeUserSettings({
    int bookId = 1,
    int chapter = 1,
    int verse = 1,
    String currentBible = SettingsRepository.defaultCurrentBible,
  }) : _reference = Reference(bookId: bookId, chapter: chapter, verse: verse),
       _currentBible = currentBible {
    _referenceListenable = ValueNotifier(_reference);
    _currentBibleListenable = ValueNotifier(_currentBible);
  }

  Reference _reference;
  late final ValueNotifier<Reference> _referenceListenable;

  int saveCalls = 0;

  @override
  Reference get currentReference => _reference;

  @override
  ValueListenable<Reference> get currentReferenceListenable =>
      _referenceListenable;

  @override
  Future<void> setCurrentReference(Reference ref) async {
    _reference = ref;
    _referenceListenable.value = ref;
    saveCalls++;
  }

  String _currentBible;
  late final ValueNotifier<String> _currentBibleListenable;

  @override
  String get currentBible => _currentBible;

  @override
  ValueListenable<String> get currentBibleListenable => _currentBibleListenable;

  @override
  Future<void> setCurrentBible(String bibleId) async {
    if (_currentBible == bibleId) return;
    _currentBible = bibleId;
    _currentBibleListenable.value = bibleId;
  }

  @override
  Future<void> clearCurrentBible() async {
    await setCurrentBible(SettingsRepository.defaultCurrentBible);
  }
}
