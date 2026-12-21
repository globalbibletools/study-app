import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reader/ui/reader_app_bar.dart';
import 'package:gbt/reader/ui/reader_body.dart';
import 'package:gbt/services/service_locator.dart';

class ReaderView extends StatefulWidget {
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
  }) : initialReference = null;

  const ReaderView.preview({super.key, required Reference reference})
    : initialReference = reference,
      reader = null,
      settings = null,
      title = null,
      drawer = null,
      bodyOverlays = const <Widget>[],
      settingsVersion = null,
      onToggleReadingSession = null,
      onReadingSessionButtonRectChanged = null,
      showReadingCheckboxGuide = false,
      scrollingEnabled = true,
      onReadingCheckboxGuideRectChanged = null,
      onReadingCheckboxGuideCompleted = null,
      onKeypadReset = null,
      routeObserver = null;

  final ReaderViewModel? reader;
  final ReaderSettingsViewModel? settings;
  final ReaderTitleBuilder? title;
  final Widget? drawer;
  final List<Widget> bodyOverlays;
  final ValueListenable<int>? settingsVersion;
  final VoidCallback? onToggleReadingSession;
  final ValueChanged<Rect?>? onReadingSessionButtonRectChanged;
  final bool showReadingCheckboxGuide;
  final bool scrollingEnabled;
  final ValueChanged<Rect?>? onReadingCheckboxGuideRectChanged;
  final VoidCallback? onReadingCheckboxGuideCompleted;
  final VoidCallback? onKeypadReset;
  final RouteObserver<Route<dynamic>>? routeObserver;
  final Reference? initialReference;

  @override
  State<ReaderView> createState() => _ReaderViewState();
}

class _ReaderViewState extends State<ReaderView> {
  ReaderViewModel? _ephemeralReader;

  bool get _isPreview => widget.initialReference != null;

  ReaderViewModel get _reader => _ephemeralReader ?? widget.reader!;

  ReaderSettingsViewModel get _settings =>
      widget.settings ?? getIt<ReaderSettingsViewModel>();

  @override
  void initState() {
    super.initState();
    if (_isPreview) {
      _ephemeralReader = ReaderViewModel.ephemeral(
        initialReference: widget.initialReference!,
      );
    }
  }

  @override
  void dispose() {
    _ephemeralReader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isPreview) {
      return Scaffold(
        appBar: ReaderAppBar(
          reader: _reader,
          config: const ReaderAppBarConfig.ephemeral(),
        ),
        body: ReaderBody(reader: _reader, settings: _settings),
      );
    }

    final reader = widget.reader!;
    return Scaffold(
      appBar: ReaderAppBar(
        reader: reader,
        config: const ReaderAppBarConfig.root(),
        title: widget.title,
        onToggleReadingSession: widget.onToggleReadingSession,
        onReadingSessionButtonRectChanged:
            widget.onReadingSessionButtonRectChanged,
      ),
      drawer: widget.drawer,
      body: Stack(
        children: [
          Listener(
            onPointerDown: (_) {
              FocusManager.instance.primaryFocus?.unfocus();
              widget.onKeypadReset?.call();
            },
            behavior: HitTestBehavior.translucent,
            child: ReaderBody(
              reader: reader,
              settings: widget.settings!,
              routeObserver: widget.routeObserver,
              settingsVersion: widget.settingsVersion,
              showReadingCheckboxGuide: widget.showReadingCheckboxGuide,
              scrollingEnabled: widget.scrollingEnabled,
              onReadingCheckboxGuideRectChanged:
                  widget.onReadingCheckboxGuideRectChanged,
              onReadingCheckboxGuideCompleted:
                  widget.onReadingCheckboxGuideCompleted,
            ),
          ),
          ...widget.bodyOverlays,
        ],
      ),
    );
  }
}
