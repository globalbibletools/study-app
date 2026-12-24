import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/design/components/windowed_list.dart';
import 'package:gbt/services/hebrew_greek/database.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/word_study/ui/search/search_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeWordStudyHebrewGreekDatabase hebrewGreekDatabase;
  late SearchPageManager manager;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();

    final settings = UserSettings();
    await settings.init();
    hebrewGreekDatabase = FakeWordStudyHebrewGreekDatabase();
    getIt.registerSingleton<UserSettings>(settings);
    getIt.registerSingleton<HebrewGreekDatabase>(hebrewGreekDatabase);
    manager = SearchPageManager();
  });

  tearDown(() async {
    await getIt.reset();
  });

  test('searchVerses normalizes the phrase into search words', () async {
    await manager.searchVerses('דָּוִד');

    final results = manager.verseResultsNotifier.value;
    expect(results, isNotNull);
    expect(results!.searchWords, isNotEmpty);
    await results.loader(
      cursor: null,
      limit: 25,
      direction: WindowedListDirection.forward,
    );
    expect(hebrewGreekDatabase.lastSearchWords, results.searchWords);
  });

  test('loader pages forward and backward with cursors', () async {
    hebrewGreekDatabase.searchReferences = [
      for (var verse = 1; verse <= 7; verse++)
        Reference(bookId: 8, chapter: 4, verse: verse),
    ];
    await manager.searchVerses('דָּוִד');
    final loader = manager.verseResultsNotifier.value!.loader;

    final first = await loader(
      cursor: null,
      limit: 3,
      direction: WindowedListDirection.forward,
    );
    expect(first.items.map((result) => result.reference.verse), [1, 2, 3]);
    expect(first.previousCursor, isNull);
    expect(first.nextCursor, 3);
    expect(first.totalCount, 7);

    final second = await loader(
      cursor: first.nextCursor,
      limit: 3,
      direction: WindowedListDirection.forward,
    );
    expect(second.items.map((result) => result.reference.verse), [4, 5, 6]);
    expect(second.previousCursor, 3);
    expect(second.nextCursor, 6);

    final last = await loader(
      cursor: second.nextCursor,
      limit: 3,
      direction: WindowedListDirection.forward,
    );
    expect(last.items.map((result) => result.reference.verse), [7]);
    expect(last.previousCursor, 6);
    expect(last.nextCursor, isNull);

    final backward = await loader(
      cursor: 4,
      limit: 3,
      direction: WindowedListDirection.backward,
    );
    expect(backward.items.map((result) => result.reference.verse), [2, 3, 4]);
    expect(backward.previousCursor, 1);
    expect(backward.nextCursor, 4);
  });

  test('loader highlights words matching normalized search words', () async {
    await manager.searchVerses('דָּוִד');
    final loader = manager.verseResultsNotifier.value!.loader;

    final page = await loader(
      cursor: null,
      limit: 25,
      direction: WindowedListDirection.forward,
    );
    final result = page.items.single;
    expect(result.words.single.text, 'דָּוִד');
    expect(result.highlightedWordIds, {result.words.single.id});

    await manager.searchVerses('שלום');
    final otherLoader = manager.verseResultsNotifier.value!.loader;
    final otherPage = await otherLoader(
      cursor: null,
      limit: 25,
      direction: WindowedListDirection.forward,
    );
    expect(otherPage.items.single.highlightedWordIds, isEmpty);
  });

  test('loader propagates search failures', () async {
    await manager.searchVerses('דָּוִד');
    hebrewGreekDatabase.throwOnSearch = true;

    final loader = manager.verseResultsNotifier.value!.loader;
    await expectLater(
      loader(cursor: null, limit: 25, direction: WindowedListDirection.forward),
      throwsA(isA<StateError>()),
    );
  });
}
