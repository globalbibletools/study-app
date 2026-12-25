import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/audio/audio_service.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/ui/bible_panel/bible_chapter.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/services/bible/bible_service.dart';
import 'package:gbt/resources/resource_language.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripture/scripture.dart';
import 'package:scripture/scripture_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../fixtures/fake_audio_service.dart';
import '../../../ui/home/common/fake_user_settings.dart';

class _FakeBibleService implements BibleService {
  final linesByBible = <String, List<UsfmLine>>{
    'first_bible': [_line('First translation')],
    'second_bible': [_line('Second translation')],
  };
  final requestedBibleIds = <String>[];

  @override
  ResourceLanguageTextDirection get currentTextDirection =>
      ResourceLanguageTextDirection.ltr;

  @override
  void addBibleResourceChangeListener(BibleResourceChangeListener listener) {}

  @override
  void removeBibleResourceChangeListener(
    BibleResourceChangeListener listener,
  ) {}

  @override
  Future<bool> bibleExists(String bibleId) async => true;

  @override
  Future<List<UsfmLine>> getChapter(
    int bookId,
    int chapter, {
    required String bibleId,
    bool acquire = true,
  }) async {
    requestedBibleIds.add(bibleId);
    return linesByBible[bibleId] ?? const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeReadingSessionViewModel extends Fake
    implements ReadingSessionViewModel {
  @override
  void attachNavigationTarget(void Function(Reference)? navigateTo) {}
}

UsfmLine _line(String text) =>
    UsfmLine(bookChapterVerse: 1001001, text: text, format: ParagraphFormat.p);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeBibleService bibleService;
  late FakeUserSettings settings;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await getIt.reset();
    getIt.registerLazySingleton<ReaderSettingsViewModel>(
      () => ReaderSettingsViewModel(),
    );
    settings = FakeUserSettings(currentBible: 'first_bible');
    await settings.init();
    bibleService = _FakeBibleService();
    getIt.registerSingleton<UserSettings>(settings);
    getIt.registerSingleton<BibleService>(bibleService);
    getIt.registerSingleton<BibleNavigation>(BibleNavigation.withCounts({}));
    getIt.registerSingleton<AudioService>(FakeAudioService());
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

    expect(bibleService.requestedBibleIds, ['first_bible']);
    expect(chapter.translation.value!.first.text, 'First translation');

    await settings.setCurrentBible('second_bible');
    await tester.pumpAndSettle();

    expect(bibleService.requestedBibleIds, ['first_bible', 'second_bible']);
    expect(chapter.translation.value!.first.text, 'Second translation');

    reader.reloadChaptersForBible('second_bible');
    await tester.pumpAndSettle();

    expect(bibleService.requestedBibleIds, [
      'first_bible',
      'second_bible',
      'second_bible',
    ]);
  });
}
