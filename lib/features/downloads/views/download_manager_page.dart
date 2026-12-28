import 'package:material_ui/material_ui.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/elements/DropdownInput.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/features/downloads/components/resource_section.dart';
import 'package:gbt/features/downloads/download_manager_view_model.dart';

class DownloadManagerPage extends StatefulWidget {
  const DownloadManagerPage({super.key});

  @override
  State<DownloadManagerPage> createState() => _DownloadManagerPageState();
}

class _DownloadManagerPageState extends State<DownloadManagerPage> {
  late final DownloadManagerViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = DownloadManagerViewModel();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, child) {
        final l10n = AppLocalizations.of(context)!;
        final languages = _viewModel.languages;

        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.downloads),
            actions: [
              Button.icon(
                icon: Icons.refresh,
                isLoading: _viewModel.isRefreshing,
                onPressed: _viewModel.isRefreshing ? null : _viewModel.refresh,
              ),
            ],
          ),
          body: Column(
            children: [
              if (languages.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: DropdownInput<String?>(
                    value: _viewModel.selectedLang,
                    leadingIcon: Icons.language,
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text(l10n.allLanguages),
                      ),
                      ...languages.map(
                        (language) => DropdownMenuItem<String?>(
                          value: language.code,
                          child: Text(language.name),
                        ),
                      ),
                    ],
                    onChanged: _viewModel.selectLanguage,
                  ),
                ),
              Expanded(
                child: ListView(
                  children: [
                    ResourceSection(
                      viewModel: _viewModel,
                      resourceType: ResourceType.gloss,
                      title: l10n.glosses,
                      icon: Icons.translate,
                    ),
                    ResourceSection(
                      viewModel: _viewModel,
                      resourceType: ResourceType.bible,
                      title: l10n.bibles,
                      icon: Icons.book,
                    ),
                    ResourceSection(
                      viewModel: _viewModel,
                      resourceType: ResourceType.audio,
                      title: l10n.audio,
                      icon: Icons.headphones,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
