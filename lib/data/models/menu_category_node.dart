/// ═══════════════════════════════════════════════════════════════════════════
/// TigerBay International — MenuCategoryNode Model
/// ═══════════════════════════════════════════════════════════════════════════
/// Represents a node in the hierarchical menu structure driven dynamically
/// by Supabase `public.menu_categories` (including multi-branch `branch_ids`).
class MenuCategoryNode {
  final String id;
  final String menuType;
  final String? parentId;
  final String name;
  final String? description;
  final String? imageUrl;
  final int displayOrder;
  final bool isActive;
  final int? branchId;
  final List<int> branchIds;
  final List<MenuCategoryNode> subcategories;

  const MenuCategoryNode({
    required this.id,
    required this.menuType,
    this.parentId,
    required this.name,
    this.description,
    this.imageUrl,
    this.displayOrder = 0,
    this.isActive = true,
    this.branchId,
    this.branchIds = const [],
    this.subcategories = const [],
  });

  bool get hasChildren => subcategories.isNotEmpty;

  /// Returns the effective list of branch IDs assigned to this category.
  /// An empty list means Global (available across all branches).
  List<int> get effectiveBranchIds {
    if (branchIds.isNotEmpty) return branchIds;
    if (branchId != null) return [branchId!];
    return const [];
  }

  /// Checks whether this category should appear for [targetBranchId].
  /// - If [targetBranchId] is null ("All Sites"), returns true.
  /// - If [effectiveBranchIds] is empty (Global category), returns true.
  /// - Otherwise returns true if [targetBranchId] is in [effectiveBranchIds].
  bool matchesBranch(int? targetBranchId) {
    if (targetBranchId == null) return true;
    final ids = effectiveBranchIds;
    if (ids.isEmpty) return true;
    return ids.contains(targetBranchId);
  }

  MenuCategoryNode copyWith({
    String? id,
    String? menuType,
    String? parentId,
    String? name,
    String? description,
    String? imageUrl,
    int? displayOrder,
    bool? isActive,
    int? branchId,
    List<int>? branchIds,
    List<MenuCategoryNode>? subcategories,
  }) {
    return MenuCategoryNode(
      id: id ?? this.id,
      menuType: menuType ?? this.menuType,
      parentId: parentId ?? this.parentId,
      name: name ?? this.name,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      displayOrder: displayOrder ?? this.displayOrder,
      isActive: isActive ?? this.isActive,
      branchId: branchId ?? this.branchId,
      branchIds: branchIds ?? this.branchIds,
      subcategories: subcategories ?? this.subcategories,
    );
  }

  factory MenuCategoryNode.fromJson(Map<String, dynamic> json) {
    final parsedBranchId = json['branch_id'] is int
        ? json['branch_id'] as int
        : int.tryParse(json['branch_id']?.toString() ?? '');

    final List<int> parsedBranchIds = [];
    final rawBranchIds = json['branch_ids'];
    if (rawBranchIds is List) {
      for (final item in rawBranchIds) {
        final id = item is int ? item : int.tryParse(item?.toString() ?? '');
        if (id != null && !parsedBranchIds.contains(id)) {
          parsedBranchIds.add(id);
        }
      }
    }
    if (parsedBranchIds.isEmpty && parsedBranchId != null) {
      parsedBranchIds.add(parsedBranchId);
    }

    return MenuCategoryNode(
      id: json['id']?.toString() ?? '',
      menuType: (json['menu_type'] as String?)?.trim().toLowerCase() ?? 'food',
      parentId: json['parent_id']?.toString(),
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      imageUrl: json['image_url']?.toString(),
      displayOrder: json['display_order'] is int
          ? json['display_order'] as int
          : int.tryParse(json['display_order']?.toString() ?? '0') ?? 0,
      isActive: json['is_active'] == true,
      branchId: parsedBranchId,
      branchIds: parsedBranchIds,
      subcategories: const [],
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'menu_type': menuType,
        'parent_id': parentId,
        'name': name,
        'description': description,
        'image_url': imageUrl,
        'display_order': displayOrder,
        'is_active': isActive,
        'branch_id': branchId,
        'branch_ids': branchIds,
      };

  /// Builds a nested category tree from flat Supabase `menu_categories` rows.
  /// Inactive categories (`is_active == false`) and their children are excluded.
  static List<MenuCategoryNode> buildTree(List<MenuCategoryNode> flatList) {
    final activeNodes = flatList.where((n) => n.isActive).toList();
    final activeIds = activeNodes.map((n) => n.id).toSet();

    final Map<String, List<MenuCategoryNode>> childrenMap = {};
    final List<MenuCategoryNode> roots = [];

    for (final node in activeNodes) {
      if (node.parentId == null || node.parentId!.isEmpty) {
        roots.add(node);
      } else if (activeIds.contains(node.parentId)) {
        childrenMap.putIfAbsent(node.parentId!, () => []).add(node);
      }
    }

    roots.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

    MenuCategoryNode attachChildren(MenuCategoryNode parent) {
      final children = childrenMap[parent.id] ?? [];
      children.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
      final resolvedChildren = children.map(attachChildren).toList();
      return parent.copyWith(subcategories: resolvedChildren);
    }

    return roots.map(attachChildren).toList();
  }
}
