import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gbt/domains/resources/cancel_token.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/features/downloads/components/download_progress_dialog.dart';
import 'package:gbt/features/downloads/download_manager_view_model.dart';
import 'package:gbt/features/downloads/resource_tree_node.dart';

class ResourceSection extends StatelessWidget {
  const ResourceSection({
    super.key,
    required this.viewModel,
    required this.resourceType,
    required this.title,
    required this.icon,
  });

  final DownloadManagerViewModel viewModel;
  final ResourceType resourceType;
  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final resources = viewModel.resourcesFor(resourceType);
    final descendantStaleCount = resources.fold(
      0,
      (count, child) =>
          count + child.descendantStaleCount + (child.needsUpdate ? 1 : 0),
    );

    return ExpansionTile(
      key: PageStorageKey('section_${resourceType.name}'),
      controlAffinity: ListTileControlAffinity.leading,
      shape: Border(),
      collapsedShape: Border(),
      title: Text.rich(
        TextSpan(
          children: [
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.only(right: 4, bottom: 3),
                child: Icon(icon, size: 16),
              ),
            ),
            TextSpan(text: title),
            if (descendantStaleCount > 0)
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.only(right: 4, bottom: 3),
                  child: Container(
                    margin: const EdgeInsets.only(left: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: Colors.orange,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$descendantStaleCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      children: [
        _ResourceGroup(
          viewModel: viewModel,
          resourceType: resourceType,
          resources: resources,
        ),
      ],
    );
  }
}

class _ResourceGroup extends StatelessWidget {
  const _ResourceGroup({
    required this.viewModel,
    required this.resources,
    required this.resourceType,
  });

  final DownloadManagerViewModel viewModel;
  final List<ResourceTreeNode> resources;
  final ResourceType resourceType;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: 16),
      child: Column(
        children: resources
            .map(
              (resource) => _DownloadTile(
                key: ValueKey('${resourceType.name}_${resource.id}'),
                viewModel: viewModel,
                resource: resource,
                resourceType: resourceType,
              ),
            )
            .toList(),
      ),
    );
  }
}

class _DownloadTile extends StatelessWidget {
  final DownloadManagerViewModel viewModel;
  final ResourceTreeNode resource;
  final ResourceType resourceType;

  const _DownloadTile({
    super.key,
    required this.viewModel,
    required this.resourceType,
    required this.resource,
  });

  Future<void> _download(BuildContext context) async {
    try {
      await DownloadProgressDialog.show(
        context: context,
        task: (progress, cancelToken) async {
          await viewModel.downloadResource(
            resourceType,
            resource.id,
            onProgress: (value) => progress.value = value,
            cancelToken: cancelToken,
          );
        },
      );
    } on DownloadCanceledException {
      // Cancelling is a user outcome, not an error.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final busy = viewModel.isResourceBusy(resourceType, resource.id);

    Widget trailing;
    if (resource.needsUpdate) {
      trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Button.icon(
            icon: Icons.refresh,
            text: l10n.download,
            onPressed: busy ? null : () => _download(context),
          ),
          Button.icon(
            icon: Icons.delete,
            text: l10n.delete,
            onPressed: busy
                ? null
                : () => viewModel.deleteResource(resourceType, resource.id),
          ),
        ],
      );
    } else {
      trailing = Button.icon(
        icon: resource.isInstalled ? Icons.delete : Icons.download,
        text: resource.isInstalled ? l10n.delete : l10n.download,
        onPressed: busy
            ? null
            : (resource.isInstalled
                  ? () => viewModel.deleteResource(resourceType, resource.id)
                  : () => _download(context)),
      );
    }

    if (resource.children.isEmpty) {
      return ListTile(title: Text(resource.resourceName), trailing: trailing);
    } else {
      final nestedCount = resource.descendantStaleCount;
      return ExpansionTile(
        key: PageStorageKey('section_${resourceType.name}_${resource.id}'),
        title: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: resource.resourceName),
              if (nestedCount > 0)
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 4, bottom: 3),
                    child: Container(
                      margin: const EdgeInsets.only(left: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: Colors.orange,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$nestedCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        controlAffinity: ListTileControlAffinity.leading,
        shape: Border(),
        collapsedShape: Border(),
        children: [
          _ResourceGroup(
            viewModel: viewModel,
            resourceType: resourceType,
            resources: resource.children,
          ),
        ],
      );
    }
  }
}
