import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:gbt/domains/changelog/changelog_entry.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/services/logging/log.dart';

typedef ChangelogAssetLoader = Future<String> Function(String path);

class ChangelogRepository {
  ChangelogRepository(this._settings, {ChangelogAssetLoader? assetLoader})
    : _loadAsset = assetLoader ?? rootBundle.loadString;

  final SettingsRepository _settings;
  final ChangelogAssetLoader _loadAsset;

  String? _cachedLanguageCode;
  Future<List<ChangelogEntry>>? _cachedEntries;

  Future<void> init() async {
    if (_settings.lastSeenChangelogVersion.value != null) return;

    try {
      final entries = await loadEntries(const Locale('en'));
      if (entries.isEmpty) return;
      await _persistLatestSeen(entries);
    } catch (err, stack) {
      error(
        'Failed to initialize changelog seen version',
        error: err,
        stackTrace: stack,
      );
    }
  }

  Future<List<ChangelogEntry>> loadEntries(Locale locale) {
    final languageCode = locale.languageCode;
    final cached = _cachedEntries;
    if (cached != null && _cachedLanguageCode == languageCode) {
      return cached;
    }

    final future = _loadCached(languageCode);
    _cachedLanguageCode = languageCode;
    _cachedEntries = future;
    return future;
  }

  Future<ChangelogEntry?> latestUnseenMajor(Locale locale) async {
    if (_settings.lastSeenChangelogVersion.value == null) return null;

    final entries = await loadEntries(locale);
    ChangelogEntry? latest;
    for (final entry in unseenEntries(entries)) {
      if (entry.type == ChangelogEntryType.major) {
        latest = entry;
      }
    }
    return latest;
  }

  List<ChangelogEntry> unseenEntries(List<ChangelogEntry> entries) {
    final lastSeen = _settings.lastSeenChangelogVersion.value;
    if (lastSeen == null) return const [];

    final lastSeenIndex = entries.indexWhere(
      (entry) => entry.version == lastSeen,
    );
    if (lastSeenIndex == -1) return const [];

    return entries.sublist(lastSeenIndex + 1);
  }

  Future<void> markLatestSeen() async {
    final entries = await _cachedEntries;
    if (entries == null || entries.isEmpty) return;

    if (_settings.lastSeenChangelogVersion.value == entries.last.version) {
      return;
    }

    await _persistLatestSeen(entries);
  }

  Future<void> _persistLatestSeen(List<ChangelogEntry> entries) async {
    final latestVersion = entries.last.version;
    await _settings.lastSeenChangelogVersion.set(latestVersion);
    info('Set latest changelog version to $latestVersion');
  }

  Future<List<ChangelogEntry>> _loadCached(String languageCode) async {
    try {
      return await _load(languageCode);
    } catch (_) {
      if (_cachedLanguageCode == languageCode) {
        _cachedLanguageCode = null;
        _cachedEntries = null;
      }
      rethrow;
    }
  }

  Future<List<ChangelogEntry>> _load(String languageCode) async {
    var json = await _tryLoad('assets/l10n/changelog_$languageCode.json');
    if (json == null) {
      warn(
        'Missing changelog asset for $languageCode. Falling back to English',
      );

      json = await _tryLoad('assets/l10n/changelog_en.json');
      if (json == null) {
        error('Missing English fallback changelog asset for $languageCode.');
        throw StateError('Missing changelog asset for $languageCode.');
      }
    }

    try {
      return ChangelogEntry.fromJsonArray(json);
    } catch (err, stack) {
      error(
        'Changelog file for $languageCode is invalid',
        error: err,
        stackTrace: stack,
      );
      rethrow;
    }
  }

  Future<String?> _tryLoad(String path) async {
    try {
      return await _loadAsset(path);
    } catch (_) {
      return null;
    }
  }
}
