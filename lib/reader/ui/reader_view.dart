import 'package:material_ui/material_ui.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reader/ui/reader_app_bar.dart';
import 'package:gbt/reader/ui/reader_body.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';

class ReaderView extends StatefulWidget {
  const ReaderView.root({
    super.key,
    this.drawer,
    this.onReadingSessionButtonRectChanged,
    this.showReadingCheckboxGuide = false,
    this.scrollingEnabled = true,
    this.onReadingCheckboxGuideRectChanged,
    this.onReadingCheckboxGuideCompleted,
    this.routeObserver,
  }) : initialReference = null;

  const ReaderView.preview({super.key, required Reference reference})
    : initialReference = reference,
      drawer = null,
      onReadingSessionButtonRectChanged = null,
      showReadingCheckboxGuide = false,
      scrollingEnabled = true,
      onReadingCheckboxGuideRectChanged = null,
      onReadingCheckboxGuideCompleted = null,
      routeObserver = null;

  final Widget? drawer;
  final ValueChanged<Rect?>? onReadingSessionButtonRectChanged;
  final bool showReadingCheckboxGuide;
  final bool scrollingEnabled;
  final ValueChanged<Rect?>? onReadingCheckboxGuideRectChanged;
  final VoidCallback? onReadingCheckboxGuideCompleted;
  final RouteObserver<Route<dynamic>>? routeObserver;
  final Reference? initialReference;

  @override
  State<ReaderView> createState() => _ReaderViewState();
}

class _ReaderViewState extends State<ReaderView> {
  final _settings = getIt<ReaderSettingsViewModel>();
  final _userSettings = getIt<UserSettings>();
  final _readingSession = getIt<ReadingSessionViewModel>();
  late final ReaderViewModel _reader;

  bool get _isPreview => widget.initialReference != null;

  @override
  void initState() {
    super.initState();
    if (_isPreview) {
      final reader = ReaderViewModel.ephemeral(
        initialReference: widget.initialReference!,
        readerSettings: _settings,
      );
      reader.flashVerse(widget.initialReference!);
      _reader = reader;
    } else {
      _reader = ReaderViewModel.root(
        settings: _userSettings,
        session: _readingSession,
        readerSettings: _settings,
      );
    }
  }

  @override
  void dispose() {
    _reader.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isPreview) {
      return Scaffold(
        appBar: ReaderAppBar.ephemeral(
          reader: _reader,
          reference: widget.initialReference!,
        ),
        body: ReaderBody(reader: _reader, settings: _settings),
      );
    }

    return Scaffold(
      appBar: ReaderAppBar.root(
        reader: _reader,
        onReadingSessionButtonRectChanged:
            widget.onReadingSessionButtonRectChanged,
      ),
      drawer: widget.drawer,
      body: Listener(
        onPointerDown: (_) {
          FocusManager.instance.primaryFocus?.unfocus();
        },
        behavior: HitTestBehavior.translucent,
        child: ReaderBody(
          reader: _reader,
          settings: _settings,
          routeObserver: widget.routeObserver,
          showReadingCheckboxGuide: widget.showReadingCheckboxGuide,
          scrollingEnabled: widget.scrollingEnabled,
          onReadingCheckboxGuideRectChanged:
              widget.onReadingCheckboxGuideRectChanged,
          onReadingCheckboxGuideCompleted:
              widget.onReadingCheckboxGuideCompleted,
        ),
      ),
    );
  }
}
