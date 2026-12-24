import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/elements/Spinner.dart';
import 'package:gbt/design/scripture_typography.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/services/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';

Future<void> showParallelTranslationsSheet(
  BuildContext context, {
  VoidCallback? onChanged,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (context) {
      return DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) {
          return ParallelTranslationsSheet(
            scrollController: scrollController,
            onChanged: onChanged,
          );
        },
      );
    },
  );
}

class ParallelTranslationsSheet extends StatefulWidget {
  const ParallelTranslationsSheet({
    super.key,
    this.scrollController,
    this.onChanged,
  });

  final ScrollController? scrollController;
  final VoidCallback? onChanged;

  @override
  State<ParallelTranslationsSheet> createState() =>
      _ParallelTranslationsSheetState();
}

class _ParallelTranslationsSheetState extends State<ParallelTranslationsSheet> {
  final _resourceService = getIt<ResourceService>();
  final _settings = getIt<UserSettings>();

  List<Resource> _resources = [];
  bool _loading = true;
  late Set<String> _selectedBibles;

  @override
  void initState() {
    super.initState();
    _selectedBibles = _settings.occurrenceParallelBibles.toSet();
    _loadResources();
  }

  Future<void> _loadResources() async {
    try {
      final resources = await _resourceService.getResourcesByType(
        ResourceType.bible,
      );
      if (mounted) {
        setState(() {
          _resources = resources;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _toggleBible(Resource resource) async {
    final isInstalled =
        resource.installableDetails?.installState == InstallState.installed ||
        await _resourceService.resourceExists(ResourceType.bible, resource.id);

    if (!isInstalled) {
      if (!mounted) return;
      try {
        await _resourceService.acquireResource(
          ResourceType.bible,
          resource.id,
          respectDeclineCache: false,
        );
      } on ResourceAcquisitionException {
        return;
      }
      if (!mounted) return;
    }

    setState(() {
      if (_selectedBibles.contains(resource.id)) {
        _selectedBibles.remove(resource.id);
      } else {
        _selectedBibles.add(resource.id);
      }
    });

    await _settings.setOccurrenceParallelBibles(_selectedBibles.toList());
    widget.onChanged?.call();
    await _loadResources();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final bibleTheme = context.scriptureTypography.bible;

    return Column(
      children: [
        Container(
          margin: const EdgeInsets.symmetric(vertical: 8.0),
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Row(
            children: [
              Text(
                l10n.parallelTranslations,
                style: bibleTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Button.icon(
                icon: Icons.close,
                text: l10n.close,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _loading
              ? const Center(child: Spinner(size: 36))
              : _resources.isEmpty
              ? Center(
                  child: Text(
                    l10n.bibleTranslation,
                    style: bibleTheme.bodyMedium,
                  ),
                )
              : ListView.builder(
                  controller: widget.scrollController,
                  itemCount: _resources.length,
                  itemBuilder: (context, index) {
                    final resource = _resources[index];
                    final isSelected = _selectedBibles.contains(resource.id);
                    final isInstalled =
                        resource.installableDetails?.installState ==
                        InstallState.installed;

                    return CheckboxListTile(
                      value: isSelected,
                      onChanged: (_) => _toggleBible(resource),
                      title: Text(
                        resource.resourceName.isNotEmpty
                            ? resource.resourceName
                            : resource.id,
                        style: bibleTheme.bodyLarge?.copyWith(
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                      subtitle:
                          resource.creatorName != null &&
                              resource.creatorName!.isNotEmpty
                          ? Text(
                              resource.creatorName!,
                              style: bibleTheme.bodyMedium,
                            )
                          : null,
                      secondary: !isInstalled
                          ? Button.icon(
                              icon: Icons.download,
                              text: l10n.download,
                              onPressed: () => _toggleBible(resource),
                            )
                          : null,
                    );
                  },
                ),
        ),
      ],
    );
  }
}
