import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../data/database.dart';
import '../../services/store_budgets.dart';
import '../../utils/spend_math.dart';
import '../../utils/streams.dart';
import '../lists/list_card.dart';
import '../widgets/confirm_dialog.dart';
import '../theme/app_theme.dart';
import '../widgets/add_fab.dart';
import '../widgets/calculator_sheet.dart';
import '../widgets/category_style.dart';
import '../widgets/money_text.dart';
import '../widgets/search_field.dart';
import 'save_history_flow.dart';
import 'store_dialogs.dart';

/// Cart on the left. Purchase budget on the right when [showBudget] is on.
class _StoreSummary extends StatefulWidget {
  const _StoreSummary({
    required this.total,
    required this.cart,
    required this.showTotal,
    required this.showBudget,
    this.storeId,
    this.budgetEpoch = 0,
  });

  final double total;
  final double cart;
  final bool showTotal;
  final bool showBudget;
  final String? storeId;
  final int budgetEpoch;

  @override
  State<_StoreSummary> createState() => _StoreSummaryState();
}

class _StoreSummaryState extends State<_StoreSummary> {
  double? _usd;
  var _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _StoreSummary oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.storeId != widget.storeId ||
        oldWidget.budgetEpoch != widget.budgetEpoch) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loaded = false);
    final id = widget.storeId;
    final usd = id == null ? null : await StoreBudgets.get(id);
    if (!mounted) return;
    setState(() {
      _usd = usd;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final cartStyle = widget.showBudget
        ? theme.textTheme.headlineSmall
        : theme.textTheme.displaySmall;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.all(18),
      decoration: AppTheme.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'En carrito',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: AppTheme.sage,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    MoneyText(
                      widget.cart,
                      style: cartStyle?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: AppTheme.ink700,
                        letterSpacing: -0.6,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.showBudget)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Presupuesto de compra',
                        textAlign: TextAlign.end,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: AppTheme.sage,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (!_loaded)
                        const SizedBox(
                          height: 28,
                          width: 28,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else if (_usd == null)
                        Text(
                          '—',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: muted,
                          ),
                        )
                      else
                        MoneyText(
                          _usd!,
                          textAlign: TextAlign.end,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ink700,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
          if (widget.showTotal) ...[
            const Divider(height: 24),
            Text(
              'Total de la lista',
              style: theme.textTheme.labelMedium?.copyWith(color: muted),
            ),
            const SizedBox(height: 2),
            MoneyText(
              widget.total,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

typedef _Data = (
  List<ShoppingList>,
  List<ListItem>,
  List<Product>,
  List<Category>,
  List<Store>,
);

/// Lists of one store. [store] null = lists without a (known) store.
class StoreListsPage extends StatefulWidget {
  const StoreListsPage({super.key, required this.store});

  final Store? store;

  @override
  State<StoreListsPage> createState() => _StoreListsPageState();
}

class _StoreListsPageState extends State<StoreListsPage> {
  Stream<_Data>? _stream;
  final _search = TextEditingController();
  String? _name;
  var _budgetEpoch = 0;
  double _lastCart = 0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _deleteStore(Store store) async {
    final ok = await confirmDialog(
      context,
      title: 'Eliminar tienda',
      message:
          'Se eliminan la tienda y sus listas. Los productos se quedan en el inventario.',
    );
    if (ok != true || !mounted) return;
    final scope = AppScope.of(context);
    await scope.repo.deleteStore(store.id);
    await scope.sync.syncNow();
    if (mounted) Navigator.pop(context);
  }

  Future<void> _saveHistory(Store store) async {
    final ok = await runSaveStoreHistoryFlow(
      context,
      store: store,
      cartTotalUsd: _lastCart,
    );
    if (ok && mounted) setState(() => _budgetEpoch++);
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final repo = scope.repo;
    final store = widget.store;
    _stream ??= combineLatest2(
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
    return Scaffold(
      appBar: AppBar(
        title: Text(_name ?? store?.name ?? 'Sin tienda'),
        actions: [
          const CalculatorButton(),
          if (store != null)
            IconButton(
              tooltip: 'Guardar historial',
              icon: const Icon(Icons.history),
              onPressed: () => _saveHistory(store),
            ),
          if (store != null)
            IconButton(
              tooltip: 'Eliminar tienda',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _deleteStore(store),
            ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: AddFab(
        tooltip: 'Nueva lista',
        onPressed: () async {
          if (store != null) {
            await createListDialog(context, store);
            return;
          }
          final stores = await repo.watchStores().first;
          if (!context.mounted) return;
          final s = await pickStoreSheet(context, stores);
          if (s != null && context.mounted) await createListDialog(context, s);
        },
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SearchField(
            controller: _search,
            hint: 'Buscar lista',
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
                  final (allLists, items, products, categories, stores) =
                      snap.data!;
                  return _body(
                    context,
                    allLists,
                    items,
                    products,
                    categories,
                    stores,
                  );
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
    List<ShoppingList> allLists,
    List<ListItem> items,
    List<Product> products,
    List<Category> categories,
    List<Store> stores,
  ) {
    final theme = Theme.of(context);
    final store = widget.store;
    final storeIds = stores.map((s) => s.id).toSet();
    final q = searchQuery(_search);
    final lists = allLists
        .where(
          (l) => store == null
              ? l.storeId == null || !storeIds.contains(l.storeId)
              : l.storeId == store.id,
        )
        .where((l) => matchesQuery(q, [l.name]))
        .toList();
    final itemsByList = <String, List<ListItem>>{};
    for (final i in items) {
      itemsByList.putIfAbsent(i.shoppingListId, () => []).add(i);
    }
    final ownItems = [for (final l in lists) ...?itemsByList[l.id]];
    final totals = listTotals(ownItems);
    _lastCart = totals.$2;

    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 88),
      children: [
        if (store != null && (store.location?.isNotEmpty ?? false))
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Row(
              children: [
                Icon(
                  CategoryStyle.iconFor(store.icon),
                  size: 18,
                  color: AppTheme.sage,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    store.location!,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        _StoreSummary(
          total: totals.$1,
          cart: totals.$2,
          showTotal: AppScope.of(context).rates.showListGrandTotal,
          showBudget: AppScope.of(context).rates.showStoreBudget,
          storeId: store?.id,
          budgetEpoch: _budgetEpoch,
        ),
        if (lists.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text(
                'Sin listas en esta tienda',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        for (final l in lists)
          ListCard(list: l, items: itemsByList[l.id] ?? const []),
      ],
    );
  }
}
