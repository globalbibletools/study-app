import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/app_state.dart';
import 'package:gbt/audio/audio_service.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/services/app_guide/app_guide_manager.dart';
import 'package:gbt/services/bible/bible_service.dart';
import 'package:gbt/services/download/download.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/services/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/ui/home/home_manager.dart';
import 'package:scripture/scripture.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fixtures/bible_navigation_fixture.dart';
import '../../fixtures/fake_audio_service.dart';

class FakeResourceService implements ResourceService {
  @override
  void addResourceChangeListener(
    ResourceType type,
    void Function(ResourceType type, String id) listener,
  ) {}
  @override
  void removeResourceChangeListener(
    ResourceType type,
    void Function(ResourceType type, String id) listener,
  ) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeDownloadService implements DownloadService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeBibleService implements BibleService {
  @override
  ResourceLanguageTextDirection get currentTextDirection =>
      ResourceLanguageTextDirection.ltr;
  @override
  String? get currentBibleId => 'test_bible';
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
    void Function(String bibleId)? onDatabaseMissing,
  }) async => [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeReadingSessionViewModel implements ReadingSessionViewModel {
  bool disposed = false;
  void Function(Reference)? navigationTarget;
  @override
  void attachNavigationTarget(void Function(Reference)? navigateTo) {
    navigationTarget = navigateTo;
  }

  @override
  void dispose() {
    disposed = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeAppGuideManager implements AppGuideManager {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HomeManager', () {
    late HomeManager homeManager;
    late FakeReadingSessionViewModel readingSession;
    late bool homeManagerDisposed;

    setUp(() async {
      homeManagerDisposed = false;
      SharedPreferences.setMockInitialValues({});
      await getIt.reset();

      final settings = UserSettings();
      await settings.init();
      getIt.registerSingleton<UserSettings>(settings);
      getIt.registerSingleton<DownloadService>(FakeDownloadService());
      getIt.registerSingleton<ResourceService>(FakeResourceService());
      getIt.registerSingleton<AudioService>(FakeAudioService());
      getIt.registerSingleton<BibleService>(FakeBibleService());
      readingSession = FakeReadingSessionViewModel();
      getIt.registerSingleton<ReadingSessionViewModel>(readingSession);
      getIt.registerSingleton<AppGuideManager>(FakeAppGuideManager());
      getIt.registerSingleton<BibleNavigation>(createTestBibleNavigation());
      getIt.registerSingleton<AppState>(AppState());

      homeManager = HomeManager();
      getIt.registerSingleton<HomeManager>(homeManager);
    });

    tearDown(() {
      if (!homeManagerDisposed) {
        homeManager.dispose();
      }
    });

    test('construction seeds a chapter-top interval', () {
      final position = homeManager.reader.position!;
      const chapterTop = Anchor(
        Reference(bookId: 1, chapter: 1, verse: 1),
        AnchorEnd.start,
      );
      expect(position.from, chapterTop);
      expect(position.to, chapterTop);
      expect(position.t, 0);
      expect(
        homeManager.reader.displayReference,
        const Reference(bookId: 1, chapter: 1, verse: 1),
      );
    });

    test('navigateTo seeds an interval ending at the new chapter', () {
      homeManager.reader.navigateTo(
        const Reference(bookId: 1, chapter: 2, verse: 1),
      );

      final position = homeManager.reader.position!;
      const chapterTop = Anchor(
        Reference(bookId: 1, chapter: 2, verse: 1),
        AnchorEnd.start,
      );
      expect(position.from, chapterTop);
      expect(position.to, chapterTop);
      expect(
        homeManager.reader.displayReference,
        const Reference(bookId: 1, chapter: 2, verse: 1),
      );
    });

    test('dispose leaves the shared reading session alive', () {
      homeManager.dispose();
      homeManagerDisposed = true;

      expect(readingSession.disposed, isFalse);
    });
  });
}
