import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../data/database.dart';
import '../../utils/spend_math.dart';
import '../../utils/streams.dart';
import '../widgets/money_text.dart';
import '../widgets/spend_chart.dart';

/// Spend breakdown by category for a single list.
class ListSpendPage extends StatefulWidget {
  const ListSpendPage({
    super.key,
    required this.listId,
    required this.listName,
  });

  final String listId;
  final String listName;

  @override
  State<ListSpendPage> createState() => _ListSpendPageState();
}

class _ListSpendPageState extends State<ListSpendPage> {
  Stream<(List<ListItem>, List<Product>, List<Category>)>? _stream;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stream ??= combineLatest3(
      AppScope.of(context).repo.watchItems(widget.listId),
      AppScope.of(context).repo.watchProducts(),
      AppScope.of(context).repo.watchCategories(),
      (List<ListItem> i, List<Product> p, List<Category> c) => (i, p, c),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Gastos · ${widget.listName}')),
      body: StreamBuilder<(List<ListItem>, List<Product>, List<Category>)>(
        stream: _stream,
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final (items, products, categories) = snap.data!;
          final productMap = {for (final p in products) p.id: p};
          final categoryMap = {for (final c in categories) c.id: c};
          final rows = buildCategorySpend(
            spendByCategory(items, productMap),
            categoryMap,
          );
          final total = items.fold<double>(0, (s, i) => s + itemCost(i));
          final cart = items
              .where((i) => i.status == 'in_cart')
              .fold<double>(0, (s, i) => s + itemCost(i));
          final theme = Theme.of(context);

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text('Total lista', style: theme.textTheme.labelMedium),
              MoneyText(
                total,
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Text('En carrito', style: theme.textTheme.labelMedium),
              MoneyText(
                cart,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 24),
              if (rows.isEmpty)
                Text('Sin gastos aún', style: theme.textTheme.bodyMedium)
              else ...[
                StackedSpendBar(segments: rows, height: 16),
                const SizedBox(height: 12),
                SpendLegend(rows: rows),
                const SizedBox(height: 20),
                SpendBreakdown(rows: rows),
              ],
            ],
          );
        },
      ),
    );
  }
}
