import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/bible_core/audio_query_service.dart';
import 'package:gbt/domains/bible_core/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/ui/bible_panel/bible_chapter.dart';
import 'package:gbt/features/reading_session/reading_session_view_model.dart';
import 'package:gbt/domains/bible_core/bible_query_service.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripture/scripture.dart';
import 'package:scripture/scripture_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../fixtures/fake_audio_query_service.dart';
import '../../../fixtures/fake_bible_query_service.dart';
import '../../../fixtures/fake_resource_service.dart';
import '../../../ui/home/common/fake_user_settings.dart';
import '../../../fixtures/fake_resource_query_service.dart';

class _FakeReadingSessionViewModel extends Fake
    implements ReadingSessionViewModel {
  @override
  void attachNavigationTarget(void Function(Reference)? navigateTo) {}
}

UsfmLine _line(String text) =>
    UsfmLine(bookChapterVerse: 1001001, text: text, format: ParagraphFormat.p);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeBibleQueryService queryService;
  late FakeUserSettings settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    getIt.registerSingleton<ResourceQueryService>(FakeResourceQueryService());
    getIt.registerLazySingleton<ReaderSettingsViewModel>(
      () => ReaderSettingsViewModel(),
    );
    settings = FakeUserSettings(currentBible: 'first_bible');
    await settings.init();
    queryService = FakeBibleQueryService(
      linesByBible: {
        'first_bible': [_line('First translation')],
        'second_bible': [_line('Second translation')],
      },
    );
    getIt.registerSingleton<SettingsRepository>(settings);
    getIt.registerSingleton<BibleQueryService>(queryService);
    getIt.registerSingleton<ResourceService>(FakeResourceService());
    getIt.registerSingleton<BibleNavigation>(BibleNavigation.withCounts({}));
    getIt.registerSingleton<AudioQueryService>(FakeAudioQueryService());
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('reloads loaded chapter translation when current Bible changes', (
    tester,
  ) async {
    final reader = ReaderViewModel.root(
      settings: settings,
      session: _FakeReadingSessionViewModel(),
    );
    addTearDown(reader.dispose);
    final chapter = reader.chapterViewModel(1, 1);

    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: BibleChapter(
            bookId: 1,
            chapter: 1,
            verseLayout: VerseLayout.paragraph,
            reader: reader,
            readerChapterViewModel: chapter,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(queryService.requestedBibleIds, ['first_bible']);
    expect(chapter.translation.value!.first.text, 'First translation');

    await settings.currentBible.set('second_bible');
    await tester.pumpAndSettle();

    expect(queryService.requestedBibleIds, ['first_bible', 'second_bible']);
    expect(chapter.translation.value!.first.text, 'Second translation');

    reader.reloadChaptersForBible('second_bible');
    await tester.pumpAndSettle();

    expect(queryService.requestedBibleIds, [
      'first_bible',
      'second_bible',
      'second_bible',
    ]);
  });
}
