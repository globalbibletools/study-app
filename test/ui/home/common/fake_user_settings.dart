import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/settings/setting.dart';
import 'package:gbt/domains/settings/settings_repository.dart';

class _RecordingReferenceSetting extends Setting<Reference> {
  _RecordingReferenceSetting({
    required Reference initial,
    required super.defaultValue,
    required this.onSet,
  }) : super(initial, persist: (_) async {});

  final void Function() onSet;

  @override
  Future<void> set(Reference value) {
    onSet();
    return super.set(value);
  }
}

/// Minimal [SettingsRepository] double for view-model tests: only the reading
/// position and current Bible persistence API is needed, and it records
/// writes so tests can assert on dedupe behaviour.
class FakeUserSettings extends SettingsRepository {
  FakeUserSettings({
    int bookId = 1,
    int chapter = 1,
    int verse = 1,
    String currentBible = SettingsRepository.defaultCurrentBible,
  }) {
    _currentReference = _RecordingReferenceSetting(
      initial: Reference(bookId: bookId, chapter: chapter, verse: verse),
      defaultValue: const Reference(bookId: 1, chapter: 1, verse: 1),
      onSet: () => saveCalls++,
    );
    _currentBible = Setting(
      currentBible,
      defaultValue: SettingsRepository.defaultCurrentBible,
      persist: (_) async {},
    );
  }

  late final Setting<Reference> _currentReference;

  @override
  Setting<Reference> get currentReference => _currentReference;

  late final Setting<String> _currentBible;

  @override
  Setting<String> get currentBible => _currentBible;

  int saveCalls = 0;
}
