import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/app_state.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/services/app_guide/app_guide_manager.dart';
import 'package:gbt/features/reading_session/reading_session_view_model.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/ui/home/home_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

      final settings = SettingsRepository();
      await settings.init();
      getIt.registerSingleton<SettingsRepository>(settings);
      readingSession = FakeReadingSessionViewModel();
      getIt.registerSingleton<ReadingSessionViewModel>(readingSession);
      getIt.registerSingleton<AppGuideManager>(FakeAppGuideManager());
      getIt.registerSingleton<AppState>(AppState());

      homeManager = HomeManager();
    });

    tearDown(() {
      if (!homeManagerDisposed) {
        homeManager.dispose();
      }
    });

    test('dispose leaves the shared reading session alive', () {
      homeManager.dispose();
      homeManagerDisposed = true;

      expect(readingSession.disposed, isFalse);
    });
  });
}
