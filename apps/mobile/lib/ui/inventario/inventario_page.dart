import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../data/database.dart';
import '../../utils/streams.dart';
import '../categories/categories_page.dart';
import '../products/products_page.dart';
import '../theme/app_theme.dart';
import '../widgets/app_menu.dart';
import '../widgets/sync_badge.dart';

const _ink = Color(0xFF244B3C);
const _segTrack = Color(0x24244B3C);

/// Inventario: Productos y Categorías. El FAB actúa sobre la pestaña abierta.
class InventarioPage extends StatefulWidget {
  const InventarioPage({super.key, this.onLogout});

  final VoidCallback? onLogout;

  @override
  State<InventarioPage> createState() => _InventarioPageState();
}

class _InventarioPageState extends State<InventarioPage> {
  var _tab = 0;
  final _productsKey = GlobalKey<ProductsPageState>();
  final _categoriesKey = GlobalKey<CategoriesPageState>();
  Stream<(int, int)>? _counts;

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repo;
    _counts ??= combineLatest2(
      repo.watchProducts(),
      repo.watchCategories(),
      (List<Product> p, List<Category> c) => (p.length, c.length),
    );

    return Scaffold(
      backgroundColor: AppTheme.mint,
      appBar: AppBar(
        title: const Text(
          'Inventario',
          style: TextStyle(
            color: _ink,
            fontWeight: FontWeight.w600,
            fontSize: 20,
          ),
        ),
        actions: [
          const SyncBadge(),
          AppMenuButton(onLogout: widget.onLogout, gearIcon: true),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: FloatingActionButton.extended(
        key: ValueKey(_tab == 0 ? 'product' : 'category'),
        backgroundColor: _ink,
        foregroundColor: Colors.white,
        elevation: 3,
        // Theme FAB is CircleBorder — override so label fits in a pill.
        shape: const StadiumBorder(),
        extendedPadding: const EdgeInsets.symmetric(horizontal: 20),
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text(
          _tab == 0 ? 'Producto' : 'Categoría',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        onPressed: () => _tab == 0
            ? _productsKey.currentState?.openEditor()
            : _categoriesKey.currentState?.openEditor(),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: StreamBuilder<(int, int)>(
              stream: _counts,
              builder: (context, snap) {
                final products = snap.data?.$1 ?? 0;
                final categories = snap.data?.$2 ?? 0;
                return _SegmentedTabs(
                  index: _tab,
                  labels: [
                    'Productos ($products)',
                    'Categorías ($categories)',
                  ],
                  onChanged: (i) => setState(() => _tab = i),
                );
              },
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                ProductsPage(
                  key: _productsKey,
                  embedded: true,
                  onLogout: widget.onLogout,
                ),
                CategoriesPage(
                  key: _categoriesKey,
                  embedded: true,
                  onLogout: widget.onLogout,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentedTabs extends StatelessWidget {
  const _SegmentedTabs({
    required this.index,
    required this.labels,
    required this.onChanged,
  });

  final int index;
  final List<String> labels;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _segTrack,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: _SegChip(
                label: labels[i],
                selected: index == i,
                onTap: () => onChanged(i),
              ),
            ),
        ],
      ),
    );
  }
}

class _SegChip extends StatelessWidget {
  const _SegChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x14000000),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _ink,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}
