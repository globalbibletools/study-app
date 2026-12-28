import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/resources/resource.dart';
import 'package:gbt/features/downloads/resource_tree_node.dart';

Resource _resource(
  String id, {
  bool installed = false,
  String? localUpdatedAt,
  String serverUpdatedAt = 'v1',
}) => Resource(
  id: id,
  type: ResourceType.audio,
  resourceName: id,
  installableDetails: InstallableDetails(
    serverState: ServerState.available,
    serverUpdatedAt: serverUpdatedAt,
    sha256: 'sha',
    size: 1,
    url: 'https://example.com/$id',
    installState: installed
        ? InstallState.installed
        : InstallState.notInstalled,
    localUpdatedAt: localUpdatedAt,
  ),
);

void main() {
  test('builds nested resource trees by path depth', () {
    final tree = ResourceTreeNode.buildTree([
      Resource(id: 'OT', type: ResourceType.audio, resourceName: 'Old'),
      _resource('OT/reader'),
      _resource('NT/reader'),
    ]);

    expect(tree.map((node) => node.id), ['OT']);
    expect(tree.single.children.map((node) => node.id), ['OT/reader']);
  });

  test('counts installed resources whose server version is newer', () {
    final tree = ResourceTreeNode.buildTree([
      Resource(id: 'OT', type: ResourceType.audio, resourceName: 'Old'),
      _resource(
        'OT/reader',
        installed: true,
        localUpdatedAt: 'v1',
        serverUpdatedAt: 'v2',
      ),
      _resource('OT/other', installed: true, localUpdatedAt: 'v1'),
    ]);

    final stale = tree.single.children.firstWhere(
      (node) => node.id == 'OT/reader',
    );
    expect(stale.isInstalled, isTrue);
    expect(stale.needsUpdate, isTrue);
    expect(stale.descendantStaleCount, 0);

    final current = tree.single.children.firstWhere(
      (node) => node.id == 'OT/other',
    );
    expect(current.needsUpdate, isFalse);
    expect(tree.single.descendantStaleCount, 1);
  });
}
