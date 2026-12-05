import 'dart:io';

import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../data/database.dart';
import '../../utils/streams.dart';
import '../lists/add_item_sheet.dart';
import '../widgets/add_fab.dart';
import '../widgets/app_menu.dart';
import '../widgets/category_style.dart';
import '../widgets/money_text.dart';
import '../widgets/search_field.dart';
import '../widgets/soft_card.dart';
import '../widgets/sync_badge.dart';

typedef _Catalog = (List<Product>, List<Category>, List<Unit>);

const _logoutRed = Color(0xFFD32F2F);
const _noPriceBg = Color(0x14244B3C);

/// Product catalog grouped by category (sin categoría last).
class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key, this.onLogout, this.embedded = false});

  final VoidCallback? onLogout;

  /// Body only (used inside the Inventario tabs).
  final bool embedded;

  @override
  State<ProductsPage> createState() => ProductsPageState();
}

class ProductsPageState extends State<ProductsPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => widget.embedded;
  // Cached: a new stream per build restarts StreamBuilder (spinner flicker).
  Stream<_Catalog>? _stream;
  final _search = TextEditingController();
  /// Collapsed group keys (`''` = sin categoría). Empty set = all expanded.
  final Set<String> _collapsed = {};
  bool _allMinimized = false;

  static String _groupKey(String? categoryId) => categoryId ?? '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void openEditor() => _edit(context);

  void _toggleAll(Iterable<String?> keys) {
    setState(() {
      if (_allMinimized) {
        _collapsed.clear();
        _allMinimized = false;
      } else {
        _collapsed
          ..clear()
          ..addAll(keys.map(_groupKey));
        _allMinimized = true;
      }
    });
  }

  void _toggleOne(String? categoryId) {
    final key = _groupKey(categoryId);
    setState(() {
      if (_collapsed.contains(key)) {
        _collapsed.remove(key);
      } else {
        _collapsed.add(key);
      }
      _allMinimized = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final scope = AppScope.of(context);
    final repo = scope.repo;
    _stream ??= combineLatest3(
      repo.watchProducts(),
      repo.watchCategories(),
      repo.watchUnits(),
      (List<Product> p, List<Category> c, List<Unit> u) => (p, c, u),
    );
    final content = ListenableBuilder(
      listenable: scope.rates,
      builder: (context, _) => StreamBuilder<_Catalog>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Error: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final (products, categories, units) = snap.data!;
          if (products.isEmpty) {
            return Center(
              child: Text(
                'Sin productos. Crea uno.',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            );
          }
          return _grouped(context, products, categories, units);
        },
      ),
    );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: SearchField(
                controller: _search,
                hint: 'Buscar producto',
                onChanged: () => setState(() {}),
              ),
            ),
            StreamBuilder<_Catalog>(
              stream: _stream,
              builder: (context, snap) {
                final products = snap.data?.$1 ?? const <Product>[];
                if (products.isEmpty) return const SizedBox.shrink();
                final categories = snap.data?.$2 ?? const <Category>[];
                final catIds = {for (final c in categories) c.id};
                final keys = <String?>{};
                for (final p in products) {
                  keys.add(
                    (p.categoryId != null && catIds.contains(p.categoryId))
                        ? p.categoryId
                        : null,
                  );
                }
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: IconButton(
                    tooltip: _allMinimized
                        ? 'Expandir grupos'
                        : 'Minimizar grupos',
                    icon: Icon(
                      _allMinimized ? Icons.unfold_more : Icons.unfold_less,
                    ),
                    onPressed: () => _toggleAll(keys),
                  ),
                );
              },
            ),
          ],
        ),
        Expanded(child: content),
      ],
    );
    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Productos'),
        actions: [
          const SyncBadge(),
          AppMenuButton(onLogout: widget.onLogout, gearIcon: true),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: AddFab(onPressed: () => _edit(context)),
      body: body,
    );
  }

  Widget _grouped(
    BuildContext context,
    List<Product> products,
    List<Category> categories,
    List<Unit> units,
  ) {
    final catMap = {for (final c in categories) c.id: c};
    final unitMap = {for (final u in units) u.id: u};
    final q = searchQuery(_search);
    final groups = <String?, List<Product>>{};
    for (final p in products.where(
      (p) =>
          matchesQuery(q, [
            p.name,
            p.brand,
            p.barcode,
            p.description,
            catMap[p.categoryId]?.name,
          ]),
    )) {
      final key = (p.categoryId != null && catMap.containsKey(p.categoryId))
          ? p.categoryId
          : null;
      groups.putIfAbsent(key, () => []).add(p);
    }
    final keys = groups.keys.toList()
      ..sort((a, b) {
        if (a == null) return 1;
        if (b == null) return -1;
        return catMap[a]!.name.compareTo(catMap[b]!.name);
      });

    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 88),
      children: [
        for (final k in keys) ...[
          _CategoryHeader(
            name: k == null ? 'Sin categoría' : catMap[k]!.name,
            icon: CategoryStyle.iconFor(k == null ? null : catMap[k]!.icon),
            color:
                CategoryStyle.parseColor(k == null ? null : catMap[k]!.color) ??
                const Color(0xFF9E9E9E),
            count: groups[k]!.length,
            minimized: _collapsed.contains(_groupKey(k)),
            onToggle: () => _toggleOne(k),
          ),
          if (!_collapsed.contains(_groupKey(k)))
            for (final p in groups[k]!)
              _productCard(
                context,
                p,
                k == null ? null : catMap[k],
                p.unitId == null ? null : unitMap[p.unitId],
              ),
        ],
      ],
    );
  }

  String _subtitle(Product p, Unit? unit) {
    final parts = <String>[];
    final abbr = unit?.abbreviation?.trim();
    final unitName = unit?.name.trim();
    if (abbr != null && abbr.isNotEmpty) {
      parts.add(abbr);
    } else if (unitName != null && unitName.isNotEmpty) {
      parts.add(unitName);
    }
    final brand = p.brand?.trim();
    if (brand != null && brand.isNotEmpty) {
      parts.add(brand);
    } else {
      final desc = p.description?.trim();
      if (desc != null && desc.isNotEmpty) {
        parts.add(desc);
      }
    }
    if (parts.isEmpty) return 'Sin detalles';
    return parts.join(' • ');
  }

  Widget _productCard(
    BuildContext context,
    Product p,
    Category? cat,
    Unit? unit,
  ) {
    final color =
        CategoryStyle.parseColor(cat?.color) ?? const Color(0xFF9E9E9E);
    final rates = AppScope.of(context).rates;
    final repo = AppScope.of(context).repo;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final title = (p.brand != null && p.brand!.trim().isNotEmpty)
        ? '[${p.brand!.trim()}] ${p.name}'
        : p.name;
    final hasPrice = p.basePrice != null;

    return SoftCard(
      onTap: () => _edit(context, product: p),
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
      child: Row(
        children: [
          _thumb(p.localImagePath, color, cat?.icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  _subtitle(p, unit),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: muted,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (hasPrice)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatUsd(p.basePrice!),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  rates.toBs(p.basePrice!) != null
                      ? formatBs(rates.toBs(p.basePrice!)!)
                      : '— Bs',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: muted,
                  ),
                ),
              ],
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: _noPriceBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Sin precio',
                style: TextStyle(
                  color: muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, color: muted),
            onSelected: (v) async {
              if (v == 'edit') {
                await _edit(context, product: p);
                return;
              }
              if (v == 'delete') {
                final sync = AppScope.of(context).sync;
                await repo.deleteProduct(p.id);
                await sync.syncNow();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'edit',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.edit_outlined),
                  title: Text('Editar'),
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.delete_outline, color: _logoutRed),
                  title: Text(
                    'Eliminar',
                    style: TextStyle(color: _logoutRed),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _thumb(String? path, Color color, String? iconKey) {
    if (path != null && File(path).existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.file(File(path), width: 44, height: 44, fit: BoxFit.cover),
      );
    }
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(CategoryStyle.iconFor(iconKey), color: color, size: 22),
    );
  }

  /// Same form as the list "Agregar Producto" modal, without the cart toggle.
  Future<void> _edit(BuildContext context, {Product? product}) async {
    final scope = AppScope.of(context);
    final result = await showAddItemSheet(
      context: context,
      repo: scope.repo,
      product: product,
      showCart: false,
    );
    if (result == null || !context.mounted) return;
    await scope.repo.upsertProduct(
      id: product?.id,
      name: result.name,
      description: result.note,
      categoryId: result.categoryId,
      unitId: result.unitId,
      basePrice: result.unitPrice,
      localImagePath: result.imagePath,
      imagePending:
          result.imagePath != null &&
          result.imagePath != product?.localImagePath,
    );
    await scope.sync.syncNow();
  }
}

class _CategoryHeader extends StatelessWidget {
  const _CategoryHeader({
    required this.name,
    required this.icon,
    required this.color,
    required this.count,
    required this.minimized,
    required this.onToggle,
  });

  final String name;
  final IconData icon;
  final Color color;
  final int count;
  final bool minimized;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 12, 6),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                name,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '$count',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            Icon(
              minimized ? Icons.expand_more : Icons.expand_less,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
