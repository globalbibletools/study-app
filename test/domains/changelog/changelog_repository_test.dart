import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/changelog/changelog_entry.dart';
import 'package:gbt/domains/changelog/changelog_repository.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/services/logging/app_logger.dart';
import 'package:gbt/services/logging/log_statement.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fixtures/recording_log_writer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Map<String, String> assets;
  late List<String> requestedPaths;
  late SettingsRepository settings;
  late List<LogStatement> logs;

  Future<String> loadAsset(String path) async {
    requestedPaths.add(path);
    final value = assets[path];
    if (value == null) throw Exception('Missing asset: $path');
    return value;
  }

  Future<void> createSettings([Map<String, Object> values = const {}]) async {
    SharedPreferences.setMockInitialValues(values);
    settings = SettingsRepository();
    await settings.init();
    getIt.registerSingleton<SettingsRepository>(settings);
    logs.clear();
  }

  ChangelogRepository createRepository() {
    return ChangelogRepository(settings, assetLoader: loadAsset);
  }

  Map<String, dynamic> entry(
    String version,
    String date,
    String type,
    List<String> changes, {
    String? summary,
  }) {
    return {
      'version': version,
      'date': date,
      'type': type,
      if (type == 'major') 'summary': summary ?? 'Summary for $version.',
      'changes': changes,
    };
  }

  String assetFor(List<Map<String, dynamic>> entries) {
    return jsonEncode(entries);
  }

  setUp(() {
    assets = {};
    requestedPaths = [];
    final writer = RecordingLogWriter();
    logs = writer.statements;
    getIt.registerSingleton<AppLogger>(
      AppLogger(clock: () => DateTime.utc(2026, 11, 27), writers: [writer]),
    );
  });

  tearDown(() async {
    await getIt.reset();
  });

  group('init', () {
    test('sets the fresh-install marker to the latest version', () async {
      await createSettings();
      assets['assets/l10n/changelog_en.json'] = assetFor([
        entry('1.0.0', '2026-01-01', 'major', ['First.']),
        entry('1.1.0', '2026-02-01', 'minor', ['Second.']),
      ]);

      final repository = createRepository();
      await repository.init();

      expect(settings.lastSeenChangelogVersion.value, '1.1.0');
      expect(requestedPaths, ['assets/l10n/changelog_en.json']);
      expect(logs, hasLength(1));
      expect(logs.single.level, LogLevel.info);
      expect(logs.single.message, 'Set latest changelog version to 1.1.0');
    });

    test('skips loading the asset when a marker already exists', () async {
      await createSettings({'lastSeenChangelogVersion': '1.0.0'});
      assets['assets/l10n/changelog_en.json'] = assetFor([
        entry('1.0.0', '2026-01-01', 'major', ['First.']),
        entry('1.1.0', '2026-02-01', 'minor', ['Second.']),
      ]);

      final repository = createRepository();
      await repository.init();

      expect(requestedPaths, isEmpty);
      expect(settings.lastSeenChangelogVersion.value, '1.0.0');
      expect(logs, isEmpty);
    });

    test('leaves the marker null when the changelog is empty', () async {
      await createSettings();
      assets['assets/l10n/changelog_en.json'] = assetFor([]);

      final repository = createRepository();
      await repository.init();

      expect(requestedPaths, ['assets/l10n/changelog_en.json']);
      expect(settings.lastSeenChangelogVersion.value, isNull);
      expect(logs, isEmpty);
    });

    test('logs a load failure and leaves the marker null', () async {
      await createSettings();
      final repository = createRepository();

      await repository.init();

      expect(settings.lastSeenChangelogVersion.value, isNull);
      expect(logs.map((log) => log.level), contains(LogLevel.error));
      expect(
        logs.map((log) => log.message),
        contains('Failed to initialize changelog seen version'),
      );
    });
  });

  group('seen version', () {
    test('loading does not write the seen version on fresh install', () async {
      await createSettings();
      assets['assets/l10n/changelog_en.json'] = assetFor([
        entry('1.0.0', '2026-01-01', 'major', ['First.']),
        entry('1.1.0', '2026-02-01', 'minor', ['Second.']),
        entry('1.2.0', '2026-03-01', 'minor', ['Third.']),
      ]);

      final repository = createRepository();
      final entries = await repository.loadEntries(const Locale('en'));

      expect(entries, hasLength(3));
      expect(settings.lastSeenChangelogVersion.value, isNull);
      expect(repository.unseenEntries(entries), isEmpty);
    });

    test('entries after the stored version are unseen', () async {
      await createSettings({'lastSeenChangelogVersion': '1.0.0'});
      assets['assets/l10n/changelog_en.json'] = assetFor([
        entry('1.0.0', '2026-01-01', 'major', ['First.']),
        entry('1.1.0', '2026-02-01', 'minor', ['Second.']),
        entry('1.2.0', '2026-03-01', 'minor', ['Third.']),
      ]);

      final repository = createRepository();
      final entries = await repository.loadEntries(const Locale('en'));

      expect(repository.unseenEntries(entries).map((e) => e.version), [
        '1.1.0',
        '1.2.0',
      ]);
      expect(settings.lastSeenChangelogVersion.value, '1.0.0');
    });

    test(
      'markLatestSeen advances the stored version to the last entry',
      () async {
        await createSettings({'lastSeenChangelogVersion': '1.0.0'});
        assets['assets/l10n/changelog_en.json'] = assetFor([
          entry('1.0.0', '2026-01-01', 'major', ['First.']),
          entry('1.1.0', '2026-02-01', 'minor', ['Second.']),
          entry('1.2.0', '2026-03-01', 'minor', ['Third.']),
        ]);

        final repository = createRepository();
        final entries = await repository.loadEntries(const Locale('en'));
        await repository.markLatestSeen();

        expect(settings.lastSeenChangelogVersion.value, '1.2.0');
        expect(repository.unseenEntries(entries), isEmpty);
        expect(logs, hasLength(1));
        expect(logs.single.level, LogLevel.info);
        expect(logs.single.message, 'Set latest changelog version to 1.2.0');
      },
    );

    test('markLatestSeen leaves the current version unchanged', () async {
      await createSettings({'lastSeenChangelogVersion': '1.2.0'});
      assets['assets/l10n/changelog_en.json'] = assetFor([
        entry('1.0.0', '2026-01-01', 'major', ['First.']),
        entry('1.1.0', '2026-02-01', 'minor', ['Second.']),
        entry('1.2.0', '2026-03-01', 'minor', ['Third.']),
      ]);

      final repository = createRepository();
      await repository.loadEntries(const Locale('en'));
      await repository.markLatestSeen();

      expect(settings.lastSeenChangelogVersion.value, '1.2.0');
      expect(logs, isEmpty);
    });

    test('markLatestSeen no-ops when no entries are cached', () async {
      await createSettings();
      final repository = createRepository();

      await repository.markLatestSeen();

      expect(settings.lastSeenChangelogVersion.value, isNull);
      expect(logs, isEmpty);
    });

    test('an unknown stored version reports nothing unseen', () async {
      await createSettings({'lastSeenChangelogVersion': '99.0.0'});
      assets['assets/l10n/changelog_en.json'] = assetFor([
        entry('1.0.0', '2026-01-01', 'major', ['First.']),
        entry('1.1.0', '2026-02-01', 'minor', ['Second.']),
      ]);

      final repository = createRepository();
      final entries = await repository.loadEntries(const Locale('en'));

      expect(repository.unseenEntries(entries), isEmpty);
    });
  });

  group('latestUnseenMajor', () {
    test('returns null on fresh install without writing the marker', () async {
      await createSettings();
      assets['assets/l10n/changelog_en.json'] = assetFor([
        entry('1.0.0', '2026-01-01', 'major', ['First.']),
        entry('1.1.0', '2026-02-01', 'minor', ['Second.']),
      ]);

      final repository = createRepository();

      expect(await repository.latestUnseenMajor(const Locale('en')), isNull);
      expect(settings.lastSeenChangelogVersion.value, isNull);
    });

    test('returns null when no unseen entry is major', () async {
      await createSettings({'lastSeenChangelogVersion': '1.0.0'});
      assets['assets/l10n/changelog_en.json'] = assetFor([
        entry('1.0.0', '2026-01-01', 'major', ['First.']),
        entry('1.1.0', '2026-02-01', 'minor', ['Second.']),
        entry('1.2.0', '2026-03-01', 'minor', ['Third.']),
      ]);

      final repository = createRepository();

      expect(await repository.latestUnseenMajor(const Locale('en')), isNull);
      expect(settings.lastSeenChangelogVersion.value, '1.0.0');
    });

    test('returns the newest unseen major entry without writing', () async {
      await createSettings({'lastSeenChangelogVersion': '1.0.0'});
      assets['assets/l10n/changelog_en.json'] = assetFor([
        entry('1.0.0', '2026-01-01', 'major', ['First.']),
        entry('2.0.0', '2026-02-01', 'major', ['Second.']),
        entry('2.1.0', '2026-03-01', 'minor', ['Third.']),
        entry('3.0.0', '2026-04-01', 'major', ['Fourth.']),
        entry('3.1.0', '2026-05-01', 'minor', ['Fifth.']),
      ]);

      final repository = createRepository();
      final latest = await repository.latestUnseenMajor(const Locale('en'));

      expect(latest?.version, '3.0.0');
      expect(latest?.summary, 'Summary for 3.0.0.');
      expect(settings.lastSeenChangelogVersion.value, '1.0.0');
    });
  });

  group('locale loading', () {
    test('loads the locale file when it exists', () async {
      await createSettings();
      assets['assets/l10n/changelog_en.json'] = assetFor([
        entry('1.0.0', '2026-01-01', 'major', ['English.']),
      ]);
      assets['assets/l10n/changelog_es.json'] = assetFor([
        entry('1.0.0', '2026-01-01', 'major', ['Español.']),
      ]);

      final repository = createRepository();
      final entries = await repository.loadEntries(const Locale('es'));

      expect(entries.single.changes, ['Español.']);
      expect(requestedPaths, ['assets/l10n/changelog_es.json']);
    });

    test('falls back to English when the locale file is missing', () async {
      await createSettings();
      assets['assets/l10n/changelog_en.json'] = assetFor([
        entry('1.0.0', '2026-01-01', 'major', ['English.']),
      ]);

      final repository = createRepository();
      final entries = await repository.loadEntries(const Locale('es'));

      expect(entries.single.changes, ['English.']);
      expect(requestedPaths, [
        'assets/l10n/changelog_es.json',
        'assets/l10n/changelog_en.json',
      ]);
      expect(logs, hasLength(1));
      expect(logs.single.level, LogLevel.warning);
      expect(
        logs.single.message,
        'Missing changelog asset for es. Falling back to English',
      );
    });

    test('reports when the English fallback is also missing', () async {
      await createSettings();
      final repository = createRepository();

      await expectLater(
        repository.loadEntries(const Locale('es')),
        throwsStateError,
      );

      expect(logs.map((log) => log.level), [LogLevel.warning, LogLevel.error]);
      expect(logs.map((log) => log.message), [
        'Missing changelog asset for es. Falling back to English',
        'Missing English fallback changelog asset for es.',
      ]);
    });

    test('parses the entry fields', () async {
      await createSettings();
      assets['assets/l10n/changelog_en.json'] = assetFor([
        entry('1.2.3', '2026-05-06', 'major', ['One.', 'Two.']),
      ]);

      final repository = createRepository();
      final entries = await repository.loadEntries(const Locale('en'));
      final parsed = entries.single;

      expect(parsed.version, '1.2.3');
      expect(parsed.date, DateTime(2026, 5, 6));
      expect(parsed.type, ChangelogEntryType.major);
      expect(parsed.summary, 'Summary for 1.2.3.');
      expect(parsed.changes, ['One.', 'Two.']);
    });
  });

  group('cache', () {
    test('reuses the cached entries for the active locale', () async {
      await createSettings();
      assets['assets/l10n/changelog_en.json'] = assetFor([
        entry('1.0.0', '2026-01-01', 'major', ['English.']),
      ]);

      final repository = createRepository();
      final first = await repository.loadEntries(const Locale('en'));
      final second = await repository.loadEntries(const Locale('en'));

      expect(identical(first, second), isTrue);
      expect(requestedPaths, ['assets/l10n/changelog_en.json']);
    });

    test('caches an in-flight load', () async {
      await createSettings();
      final completer = Completer<String>();
      final repository = ChangelogRepository(
        settings,
        assetLoader: (path) {
          requestedPaths.add(path);
          return completer.future;
        },
      );

      final first = repository.loadEntries(const Locale('en'));
      final second = repository.loadEntries(const Locale('en'));

      expect(identical(first, second), isTrue);

      completer.complete(
        assetFor([
          entry('1.0.0', '2026-01-01', 'major', ['English.']),
        ]),
      );
      expect((await first).single.version, '1.0.0');
      expect(requestedPaths, ['assets/l10n/changelog_en.json']);
    });

    test('replaces the cache when the locale changes', () async {
      await createSettings();
      assets['assets/l10n/changelog_en.json'] = assetFor([
        entry('1.0.0', '2026-01-01', 'major', ['English.']),
      ]);
      assets['assets/l10n/changelog_es.json'] = assetFor([
        entry('1.0.0', '2026-01-01', 'major', ['Español.']),
      ]);

      final repository = createRepository();
      final firstEnglish = await repository.loadEntries(const Locale('en'));
      final spanish = await repository.loadEntries(const Locale('es'));
      final secondEnglish = await repository.loadEntries(const Locale('en'));

      expect(firstEnglish.single.changes, ['English.']);
      expect(spanish.single.changes, ['Español.']);
      expect(secondEnglish.single.changes, ['English.']);
      expect(identical(firstEnglish, secondEnglish), isFalse);
      expect(requestedPaths, [
        'assets/l10n/changelog_en.json',
        'assets/l10n/changelog_es.json',
        'assets/l10n/changelog_en.json',
      ]);
    });

    test('a superseded failed load does not clear the new cache', () async {
      await createSettings();
      final englishCompleter = Completer<String>();
      final spanishCompleter = Completer<String>();
      final repository = ChangelogRepository(
        settings,
        assetLoader: (path) {
          requestedPaths.add(path);
          return path.endsWith('changelog_es.json')
              ? spanishCompleter.future
              : englishCompleter.future;
        },
      );

      final english = repository.loadEntries(const Locale('en'));
      final englishExpectation = expectLater(english, throwsStateError);
      final spanish = repository.loadEntries(const Locale('es'));

      spanishCompleter.complete(
        assetFor([
          entry('1.0.0', '2026-01-01', 'major', ['Español.']),
        ]),
      );
      await spanish;

      englishCompleter.completeError(Exception('English failed'));
      await englishExpectation;

      final cachedSpanish = await repository.loadEntries(const Locale('es'));

      expect(cachedSpanish.single.changes, ['Español.']);
      expect(requestedPaths, [
        'assets/l10n/changelog_en.json',
        'assets/l10n/changelog_es.json',
        'assets/l10n/changelog_en.json',
      ]);
    });

    test('does not cache failed loads', () async {
      await createSettings();
      assets['assets/l10n/changelog_en.json'] = 'not json';
      final repository = createRepository();

      await expectLater(
        repository.loadEntries(const Locale('en')),
        throwsFormatException,
      );

      assets['assets/l10n/changelog_en.json'] = assetFor([
        entry('1.0.0', '2026-01-01', 'major', ['English.']),
      ]);
      final entries = await repository.loadEntries(const Locale('en'));

      expect(entries.single.changes, ['English.']);
      expect(requestedPaths, [
        'assets/l10n/changelog_en.json',
        'assets/l10n/changelog_en.json',
      ]);
      expect(logs, hasLength(1));
      expect(logs.single.level, LogLevel.error);
      expect(logs.single.message, 'Changelog file for en is invalid');
      expect(logs.single.error, isNotNull);
      expect(logs.single.stackTrace, isNotNull);
    });
  });

  group('invalid data', () {
    test('rejects non-array files and non-object entries', () async {
      await createSettings();
      final repository = createRepository();

      for (final payload in <Object>[
        {'version': '1.0.0'},
        ['not an object'],
      ]) {
        assets['assets/l10n/changelog_en.json'] = jsonEncode(payload);
        await expectLater(
          repository.loadEntries(const Locale('en')),
          throwsFormatException,
          reason: 'Expected $payload to be rejected',
        );
      }

      expect(logs, hasLength(2));
      expect(logs.map((log) => log.level), everyElement(LogLevel.error));
      expect(
        logs.map((log) => log.message),
        everyElement('Changelog file for en is invalid'),
      );
    });

    test('rejects entries whose fields have the wrong types', () async {
      await createSettings();
      final repository = createRepository();
      final valid = entry('1.0.0', '2026-01-01', 'major', ['Change.']);

      final invalidEntries = <Map<String, dynamic>>[
        {...valid, 'version': 1},
        {...valid, 'date': 20260101},
        {...valid, 'date': 'not a date'},
        {...valid, 'type': 1},
        {...valid, 'type': 'patch'},
        ({...valid}..remove('summary')),
        {...valid, 'summary': null},
        {...valid, 'summary': ''},
        {...valid, 'summary': '   '},
        {...valid, 'summary': 1},
        {...valid, 'type': 'minor'},
        {...valid, 'changes': 'not a list'},
        {
          ...valid,
          'changes': [1],
        },
      ];

      for (final invalidEntry in invalidEntries) {
        assets['assets/l10n/changelog_en.json'] = jsonEncode([invalidEntry]);
        await expectLater(
          repository.loadEntries(const Locale('en')),
          throwsFormatException,
          reason: 'Expected $invalidEntry to be rejected',
        );
      }

      expect(logs, hasLength(invalidEntries.length));
      expect(logs.map((log) => log.level), everyElement(LogLevel.error));
      expect(
        logs.map((log) => log.message),
        everyElement('Changelog file for en is invalid'),
      );
    });

    test(
      'does not fall back to English when the locale file is malformed',
      () async {
        await createSettings();
        assets['assets/l10n/changelog_en.json'] = assetFor([
          entry('1.0.0', '2026-01-01', 'major', ['English.']),
        ]);
        assets['assets/l10n/changelog_es.json'] = 'not json';

        final repository = createRepository();

        await expectLater(
          repository.loadEntries(const Locale('es')),
          throwsFormatException,
        );
        expect(requestedPaths, ['assets/l10n/changelog_es.json']);
        expect(logs, hasLength(1));
        expect(logs.single.level, LogLevel.error);
        expect(logs.single.message, 'Changelog file for es is invalid');
      },
    );
  });
}
