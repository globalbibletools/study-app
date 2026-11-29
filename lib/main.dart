import 'dart:ui' show PlatformDispatcher;

import 'package:material_ui/material_ui.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:gbt/asyncutils/cancellation.dart';
import 'package:gbt/changelog/changelog_message_resolver.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/reading_plan/ui/reading_plan_message_resolver.dart';
import 'package:gbt/services/logging/log.dart';
import 'package:gbt/services/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/about/about_message_resolver.dart';
import 'package:gbt/ui/about/log_export_message_resolver.dart';
import 'package:gbt/ui/download/download_message_resolver.dart';
import 'package:gbt/ui/home/home.dart';
import 'package:gbt/ui/home/panel_area/hebrew_greek_panel/hebrew_greek_message_resolver.dart';
import 'package:gbt/ui/messaging/message_resolver.dart';
import 'package:gbt/ui/messaging/messenger_host.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';

import 'app_state.dart';
import 'design/theme.dart';

final _messageResolvers = <MessageResolver>[
  changelogMessageResolver,
  readingPlanMessageResolver,
  downloadMessageResolver,
  aboutMessageResolver,
  logExportMessageResolver,
  hebrewGreekMessageResolver,
];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  PlatformDispatcher.instance.onError = (e, stackTrace) {
    if (e is CancelledError) return true;
    error('Unhandled error', error: e, stackTrace: stackTrace);
    return true;
  };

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
          title: 'Global Bible Tools',
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: appState.locale,
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: appState.themeMode,
          builder: (context, child) => MessengerHost(
            messenger: _messenger,
            resolvers: _messageResolvers,
            child: child ?? const SizedBox.shrink(),
          ),
          home: const HomeScreen(),
          debugShowCheckedModeBanner: false,
        );
      },
    );
  }
}
