import 'dart:ui' show PlatformDispatcher;

import 'package:material_ui/material_ui.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:gbt/asyncutils/cancellation.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/services/database/database_factory.dart';
import 'package:gbt/services/logging/log.dart';
import 'package:gbt/app/navigation.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/home/home.dart';
import 'package:gbt/ui/messaging/messenger_host.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';

import 'app_state.dart';
import 'design/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  PlatformDispatcher.instance.onError = (e, stackTrace) {
    if (e is CancelledError || e is SerialQueueClosed) return true;
    error('Unhandled error', error: e, stackTrace: stackTrace);
    return true;
  };

  await configureDatabaseFactory();
  setupServiceLocator();
  await getIt.allReady();
  info('App starting');
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.ryanheise.bg_demo.channel.audio',
    androidNotificationChannelName: 'Audio playback',
    androidNotificationOngoing: true,
  );
  // Don't await this to not block launching the app.
  getIt<ResourceService>().refresh();
  runApp(const GbtStudyApp());
}

class GbtStudyApp extends StatefulWidget {
  const GbtStudyApp({super.key});

  @override
  State<GbtStudyApp> createState() => _GbtStudyAppState();
}

class _GbtStudyAppState extends State<GbtStudyApp> {
  final appState = getIt<AppState>();
  final _messenger = getIt<MessengerViewModel>();
  final _routeObserver = RouteObserver<Route<dynamic>>();

  @override
  void initState() {
    super.initState();
    appState.init();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, child) {
        return MaterialApp(
          navigatorKey: rootNavigatorKey,
          title: 'Global Bible Tools',
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: appState.locale ?? const Locale('en'),
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: appState.themeMode,
          builder: (context, child) => MessengerHost(
            messenger: _messenger,
            child: child ?? const SizedBox.shrink(),
          ),
          navigatorObservers: [_routeObserver],
          home: HomeScreen(routeObserver: _routeObserver),
          debugShowCheckedModeBanner: false,
        );
      },
    );
  }
}
