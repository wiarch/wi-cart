import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../data/database.dart';
import '../../utils/spend_math.dart';
import '../../utils/streams.dart';
import '../lists/share_list_dialog.dart';
import '../theme/app_theme.dart';
import '../widgets/add_fab.dart';
import '../widgets/app_menu.dart';
import '../widgets/calculator_sheet.dart';
import '../widgets/category_style.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/money_text.dart';
import '../widgets/search_field.dart';
import '../widgets/soft_card.dart';
import '../widgets/sync_badge.dart';
import '../widgets/total_banner.dart';
import 'store_dialogs.dart';
import 'store_lists_page.dart';

typedef _Data = (
  List<ShoppingList>,
  List<ListItem>,
  List<Product>,
  List<Category>,
  List<Store>,
);

const _actionInk = Color(0xFF244B3C);
const _iconWell = Color(0x1A244B3C);

/// Root of the "Listas" flow: stores → lists → products.
class StoresPage extends StatefulWidget {
  const StoresPage({super.key, this.onLogout});

  final VoidCallback? onLogout;

  @override
  State<StoresPage> createState() => _StoresPageState();
}

class _StoresPageState extends State<StoresPage> {
  // Created once: rebuilding a stream on every build restarts StreamBuilder
  // and shows the spinner again (the "infinite loading" bug).
  Stream<_Data>? _stream;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Stream<_Data> _makeStream(AppScope scope) {
    final repo = scope.repo;
    return combineLatest2(
      combineLatest4(
        repo.watchActiveLists(),
        repo.watchAllItems(),
        repo.watchProducts(),
        repo.watchCategories(),
        (a, b, c, d) => (a, b, c, d),
      ),
      repo.watchStores(),
      (x, y) => (x.$1, x.$2, x.$3, x.$4, y),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    _stream ??= _makeStream(scope);
    return Scaffold(
      backgroundColor: AppTheme.mint,
      appBar: AppBar(
        title: const Text('Tiendas'),
        actions: [
          const CalculatorButton(),
          const SyncBadge(),
          AppMenuButton(onLogout: widget.onLogout, gearIcon: true),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: AddFab(
        tooltip: 'Nueva tienda',
        onPressed: () async {
          final s = await createStoreDialog(context);
          if (s != null && context.mounted) {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => StoreListsPage(store: s)),
            );
          }
        },
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SearchField(
            controller: _search,
            hint: 'Buscar tienda',
            onChanged: () => setState(() {}),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: scope.rates,
              builder: (context, _) => StreamBuilder<_Data>(
                stream: _stream,
                builder: (context, snap) {
                  if (snap.hasError) {
                    return Center(child: Text('Error: ${snap.error}'));
                  }
                  if (!snap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final (lists, items, _, _, stores) = snap.data!;
                  return _body(context, lists, items, stores);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(
    BuildContext context,
    List<ShoppingList> lists,
    List<ListItem> items,
    List<Store> stores,
  ) {
    final theme = Theme.of(context);
    final q = searchQuery(_search);
    final storeIds = stores.map((s) => s.id).toSet();
    final itemsByList = <String, List<ListItem>>{};
    for (final i in items) {
      itemsByList.putIfAbsent(i.shoppingListId, () => []).add(i);
    }
    final all = listTotals(items);
    final noStoreLists = lists
        .where((l) => l.storeId == null || !storeIds.contains(l.storeId))
        .toList();
    final hasNoStore = noStoreLists.isNotEmpty;
    final visibleStores = stores
        .where((s) => matchesQuery(q, [s.name, s.location, s.notes]))
        .toList();
    final showOrphan = hasNoStore &&
        matchesQuery(q, ['sin tienda', ...noStoreLists.map((l) => l.name)]);
    final storeCount = visibleStores.length + (showOrphan ? 1 : 0);

    if (stores.isEmpty && !hasNoStore) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 88),
        children: [
          TotalBanner(title: 'Total general', total: all.$1, cart: all.$2),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
            child: Text(
              'Crea una tienda para empezar',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 88),
      children: [
        TotalBanner(title: 'Total general', total: all.$1, cart: all.$2),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
          child: Row(
            children: [
              Text(
                'Mis tiendas',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                storeCount == 1 ? '1 tienda' : '$storeCount tiendas',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        for (final s in visibleStores)
          _storeCard(
            context,
            store: s,
            lists: lists.where((l) => l.storeId == s.id).toList(),
            itemsByList: itemsByList,
          ),
        if (showOrphan)
          _storeCard(
            context,
            store: null,
            lists: noStoreLists,
            itemsByList: itemsByList,
          ),
      ],
    );
  }

  Future<void> _storeMenu(BuildContext context, Store store, String v) async {
    final scope = AppScope.of(context);
    switch (v) {
      case 'share':
        await shareStoreDialog(context, store.id);
      case 'edit':
        final name = await storeNameDialog(context, initial: store.name);
        if (name == null || name == store.name || !context.mounted) return;
        await scope.repo.renameStore(store.id, name);
        await scope.sync.syncNow();
      case 'clone':
        await scope.repo.cloneStore(store.id);
        await scope.sync.syncNow();
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tienda clonada')),
        );
      case 'delete':
        final repo = scope.repo;
        final sync = scope.sync;
        final ok = await confirmDialog(
          context,
          title: 'Eliminar tienda',
          message:
              'Se eliminan la tienda y sus listas. Los productos se quedan en el inventario.',
        );
        if (ok != true || !context.mounted) return;
        await repo.deleteStore(store.id);
        await sync.syncNow();
    }
  }

  Widget _storeCard(
    BuildContext context, {
    required Store? store,
    required List<ShoppingList> lists,
    required Map<String, List<ListItem>> itemsByList,
  }) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final rates = AppScope.of(context).rates;
    final ownItems = [for (final l in lists) ...?itemsByList[l.id]];
    final totals = listTotals(ownItems);
    final cart = totals.$2;
    final name = store?.name ?? 'Sin tienda';
    final n = lists.length;
    final listsLabel = n == 1 ? '1 lista' : '$n listas';

    return SoftCard(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => StoreListsPage(store: store)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 4, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _iconWell,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              CategoryStyle.iconFor(store?.icon),
              color: _actionInk,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '$listsLabel • Carrito',
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatUsd(cart),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                rates.toBs(cart) != null
                    ? formatBs(rates.toBs(cart)!)
                    : '— Bs',
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ],
          ),
          if (store != null)
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert, color: muted),
              onSelected: (v) => _storeMenu(context, store, v),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'share',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.share_outlined),
                    title: Text('Compartir'),
                  ),
                ),
                PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.edit_outlined),
                    title: Text('Editar'),
                  ),
                ),
                PopupMenuItem(
                  value: 'clone',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.copy_outlined),
                    title: Text('Clonar'),
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.delete_outline),
                    title: Text('Eliminar'),
                  ),
                ),
              ],
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Icon(Icons.chevron_right, color: muted),
            ),
        ],
      ),
    );
  }
}
