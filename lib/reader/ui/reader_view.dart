import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reader/ui/reader_app_bar.dart';
import 'package:gbt/reader/ui/reader_body.dart';

class ReaderView extends StatelessWidget {
  const ReaderView.root({
    super.key,
    required this.reader,
    required this.settings,
    required this.title,
    this.drawer,
    this.bodyOverlays = const <Widget>[],
    required this.settingsVersion,
    required this.onToggleReadingSession,
    this.onReadingSessionButtonRectChanged,
    this.showReadingCheckboxGuide = false,
    this.scrollingEnabled = true,
    this.onReadingCheckboxGuideRectChanged,
    this.onReadingCheckboxGuideCompleted,
    this.onKeypadReset,
    this.routeObserver,
  });

  final ReaderViewModel reader;
  final ReaderSettingsViewModel settings;
  final ReaderTitleBuilder title;
  final Widget? drawer;
  final List<Widget> bodyOverlays;
  final ValueListenable<int> settingsVersion;
  final VoidCallback onToggleReadingSession;
  final ValueChanged<Rect?>? onReadingSessionButtonRectChanged;
  final bool showReadingCheckboxGuide;
  final bool scrollingEnabled;
  final ValueChanged<Rect?>? onReadingCheckboxGuideRectChanged;
  final VoidCallback? onReadingCheckboxGuideCompleted;
  final VoidCallback? onKeypadReset;
  final RouteObserver<Route<dynamic>>? routeObserver;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: ReaderAppBar(
        reader: reader,
        title: title,
        onToggleReadingSession: onToggleReadingSession,
        onReadingSessionButtonRectChanged: onReadingSessionButtonRectChanged,
      ),
      drawer: drawer,
      body: Stack(
        children: [
          Listener(
            onPointerDown: (_) {
              FocusManager.instance.primaryFocus?.unfocus();
              onKeypadReset?.call();
            },
            behavior: HitTestBehavior.translucent,
            child: ReaderBody(
              reader: reader,
              settings: settings,
              routeObserver: routeObserver,
              settingsVersion: settingsVersion,
              showReadingCheckboxGuide: showReadingCheckboxGuide,
              scrollingEnabled: scrollingEnabled,
              onReadingCheckboxGuideRectChanged:
                  onReadingCheckboxGuideRectChanged,
              onReadingCheckboxGuideCompleted: onReadingCheckboxGuideCompleted,
            ),
          ),
          ...bodyOverlays,
        ],
      ),
    );
  }
}
