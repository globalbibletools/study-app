import 'package:gbt/domains/resources/resource.dart';

class ResourceTreeNode {
  final String id;
  final String resourceName;
  final bool isInstalled;
  final bool needsUpdate;
  final int descendantStaleCount;
  final List<ResourceTreeNode> children;

  ResourceTreeNode({
    required this.id,
    required this.resourceName,
    required this.isInstalled,
    required this.needsUpdate,
    this.descendantStaleCount = 0,
    this.children = const [],
  });

  static List<ResourceTreeNode> buildTree(List<Resource> resourceList) {
    Map<int, Map<String, List<Resource>>> parentMap = {};

    for (final resource in resourceList) {
      var depth = 0;
      var lastIndex = 0;
      for (var i = 0; i < resource.id.length; i++) {
        if (resource.id[i] == '/') {
          depth += 1;
          lastIndex = i;
        }
      }
      final parentId = resource.id.substring(0, lastIndex);

      var depthMap = parentMap[depth];
      if (depthMap == null) {
        depthMap = {};
        parentMap[depth] = depthMap;
      }

      var siblings = depthMap[parentId];
      if (siblings == null) {
        siblings = [];
        depthMap[parentId] = siblings;
      }

      siblings.add(resource);
    }

    List<ResourceTreeNode> buildTree(int depth, String parentId) {
      final depthMap = parentMap[depth];
      if (depthMap == null) return const [];

      final children = depthMap[parentId] ?? [];

      return children.map((child) {
        final details = child.installableDetails;
        final isInstalled = details?.installState == InstallState.installed;
        final needsUpdate =
            isInstalled && details?.localUpdatedAt != details?.serverUpdatedAt;

        final children = buildTree(depth + 1, child.id);
        final descendantStaleCount = children.fold(
          0,
          (count, child) =>
              count + child.descendantStaleCount + (child.needsUpdate ? 1 : 0),
        );

        return ResourceTreeNode(
          id: child.id,
          resourceName: child.resourceName,
          isInstalled: isInstalled,
          needsUpdate: needsUpdate,
          children: children,
          descendantStaleCount: descendantStaleCount,
        );
      }).toList();
    }

    return buildTree(0, '');
  }
}
