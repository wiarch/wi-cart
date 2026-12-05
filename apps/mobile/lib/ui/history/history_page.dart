import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../app_scope.dart';
import '../../data/database.dart';
import '../../services/exchange_rate_service.dart';
import '../lists/list_detail_page.dart';
import '../theme/app_theme.dart';
import '../widgets/app_menu.dart';
import '../widgets/money_text.dart';
import '../widgets/soft_card.dart';
import '../widgets/sync_badge.dart';

enum _DateFilter { all, today, month, day }

const _ink = Color(0xFF244B3C);
const _labelSoft = Color(0xCCFFFFFF);
const _bsSoft = Color(0xB3FFFFFF);
const _pillBg = Color(0x24FFFFFF);
const _iconWell = Color(0x1A244B3C);
const _cardShadow = BoxShadow(
  color: Color(0x0A000000),
  blurRadius: 8,
  offset: Offset(0, 2),
);

const _monthNames = [
  'Enero',
  'Febrero',
  'Marzo',
  'Abril',
  'Mayo',
  'Junio',
  'Julio',
  'Agosto',
  'Septiembre',
  'Octubre',
  'Noviembre',
  'Diciembre',
];

class _HistoryGroup {
  _HistoryGroup({
    required this.store,
    required this.purchasedAt,
    required this.histories,
  });

  final String store;
  final DateTime purchasedAt;
  final List<PurchaseHistory> histories;

  double get total => histories.fold<double>(0, (s, h) => s + h.total);
}

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, this.onLogout});

  final VoidCallback? onLogout;

  @override
  State<HistoryPage> createState() => _HistoryPageState();

  static String storeTitle(PurchaseHistory h) {
    final name = h.storeLocation?.trim();
    if (name != null && name.isNotEmpty) return name;
    return 'Compra';
  }

  /// Groups tickets from the same store save (same store + purchasedAt).
  static List<_HistoryGroup> groupSessions(List<PurchaseHistory> rows) {
    final map = <String, _HistoryGroup>{};
    for (final h in rows) {
      final store = storeTitle(h);
      final key = '$store|${h.purchasedAt.toUtc().millisecondsSinceEpoch}';
      final g = map.putIfAbsent(
        key,
        () => _HistoryGroup(
          store: store,
          purchasedAt: h.purchasedAt,
          histories: [],
        ),
      );
      g.histories.add(h);
    }
    final groups = map.values.toList()
      ..sort((a, b) => b.purchasedAt.compareTo(a.purchasedAt));
    for (final g in groups) {
      g.histories.sort((a, b) => a.id.compareTo(b.id));
    }
    return groups;
  }
}

class _HistoryPageState extends State<HistoryPage> {
  static final _cardFmt = DateFormat('dd/MM/yyyy • hh:mm a');
  static final _dayFmt = DateFormat('dd/MM/yyyy');

  String? _store;
  _DateFilter _dateFilter = _DateFilter.all;
  DateTime? _pickedDay;

  List<PurchaseHistory> _applyFilters(List<PurchaseHistory> rows) {
    return rows.where((h) {
      if (_store != null && HistoryPage.storeTitle(h) != _store) {
        return false;
      }
      final local = h.purchasedAt.toLocal();
      final now = DateTime.now();
      switch (_dateFilter) {
        case _DateFilter.all:
          return true;
        case _DateFilter.today:
          return local.year == now.year &&
              local.month == now.month &&
              local.day == now.day;
        case _DateFilter.month:
          return local.year == now.year && local.month == now.month;
        case _DateFilter.day:
          final d = _pickedDay;
          if (d == null) return true;
          return local.year == d.year &&
              local.month == d.month &&
              local.day == d.day;
      }
    }).toList();
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _pickedDay ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1),
      helpText: 'Filtrar por día',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dateFilter = _DateFilter.day;
      _pickedDay = picked;
    });
  }

  Map<String, List<_HistoryGroup>> _byMonth(List<_HistoryGroup> groups) {
    final map = <String, List<_HistoryGroup>>{};
    for (final g in groups) {
      final local = g.purchasedAt.toLocal();
      final key =
          '${local.year}-${local.month.toString().padLeft(2, '0')}';
      map.putIfAbsent(key, () => []).add(g);
    }
    final keys = map.keys.toList()..sort((a, b) => b.compareTo(a));
    return {for (final k in keys) k: map[k]!};
  }

  String _monthLabel(String key) {
    final parts = key.split('-');
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    return '${_monthNames[month - 1]} $year';
  }

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repo;
    final rates = AppScope.of(context).rates;
    return Scaffold(
      backgroundColor: AppTheme.mint,
      appBar: AppBar(
        title: const Text(
          'Historial',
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
      body: StreamBuilder<List<PurchaseHistory>>(
        stream: repo.watchHistory(),
        builder: (context, snap) {
          final all = snap.data ?? [];
          if (all.isEmpty) {
            return Center(
              child: Text(
                'Sin compras finalizadas',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            );
          }

          final stores = all.map(HistoryPage.storeTitle).toSet().toList()
            ..sort();
          final groups = HistoryPage.groupSessions(_applyFilters(all));
          final months = _byMonth(groups);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: _FilterField(
                        label: 'Tienda',
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String?>(
                            value: _store,
                            isExpanded: true,
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('Todas'),
                              ),
                              for (final s in stores)
                                DropdownMenuItem<String?>(
                                  value: s,
                                  child: Text(
                                    s,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (v) => setState(() => _store = v),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _FilterField(
                        label: 'Fecha',
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<_DateFilter>(
                            value: _dateFilter,
                            isExpanded: true,
                            items: [
                              const DropdownMenuItem(
                                value: _DateFilter.all,
                                child: Text('Todas'),
                              ),
                              const DropdownMenuItem(
                                value: _DateFilter.today,
                                child: Text('Hoy'),
                              ),
                              const DropdownMenuItem(
                                value: _DateFilter.month,
                                child: Text('Este mes'),
                              ),
                              DropdownMenuItem(
                                value: _DateFilter.day,
                                child: Text(
                                  _pickedDay == null
                                      ? 'Elegir día'
                                      : _dayFmt.format(_pickedDay!),
                                ),
                              ),
                            ],
                            onChanged: (v) async {
                              if (v == null) return;
                              if (v == _DateFilter.day) {
                                await _pickDay();
                                return;
                              }
                              setState(() {
                                _dateFilter = v;
                                _pickedDay = null;
                              });
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_dateFilter == _DateFilter.day)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _pickDay,
                    icon: const Icon(Icons.calendar_today_outlined, size: 16),
                    label: Text(
                      _pickedDay == null
                          ? 'Elegir día'
                          : _dayFmt.format(_pickedDay!),
                    ),
                  ),
                ),
              Expanded(
                child: groups.isEmpty
                    ? const Center(child: Text('Sin resultados con ese filtro'))
                    : ListenableBuilder(
                        listenable: rates,
                        builder: (context, _) {
                          final entries = months.entries.toList();
                          return ListView.builder(
                            padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
                            itemCount: entries.length,
                            itemBuilder: (context, mi) {
                              final entry = entries[mi];
                              final monthGroups = entry.value;
                              final n = monthGroups.length;
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      20,
                                      12,
                                      20,
                                      6,
                                    ),
                                    child: Row(
                                      children: [
                                        Text(
                                          _monthLabel(entry.key),
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        const Spacer(),
                                        Text(
                                          n == 1 ? '1 compra' : '$n compras',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  for (final g in monthGroups)
                                    _PurchaseCard(
                                      group: g,
                                      dateLabel: _cardFmt.format(
                                        g.purchasedAt.toLocal(),
                                      ),
                                      rates: rates,
                                    ),
                                ],
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FilterField extends StatelessWidget {
  const _FilterField({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: AppTheme.card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      ),
      child: child,
    );
  }
}

class _PurchaseCard extends StatelessWidget {
  const _PurchaseCard({
    required this.group,
    required this.dateLabel,
    required this.rates,
  });

  final _HistoryGroup group;
  final String dateLabel;
  final ExchangeRateService rates;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final listsLabel = group.histories.length == 1
        ? '1 lista'
        : '${group.histories.length} listas';
    return SoftCard(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => HistoryListsPage(group: group)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _iconWell,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.receipt_long_outlined, color: _ink),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group.store,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '$dateLabel • $listsLabel',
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
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatUsd(group.total),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                rates.toBs(group.total) != null
                    ? formatBs(rates.toBs(group.total)!)
                    : '— Bs',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: muted),
              ),
            ],
          ),
          Icon(Icons.chevron_right, color: muted),
        ],
      ),
    );
  }
}

class HistoryListsPage extends StatelessWidget {
  const HistoryListsPage({super.key, required this.group});

  final _HistoryGroup group;

  static final _fmt = DateFormat('dd/MM/yyyy • hh:mm a');

  @override
  Widget build(BuildContext context) {
    final rates = AppScope.of(context).rates;
    final first = group.histories.first;
    final budget = first.budgetUsd;
    final listsSum = group.total;
    final spent = first.sessionSpentUsd ?? listsSum;
    final diff = budget == null ? null : budget - spent;
    final n = group.histories.length;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return Scaffold(
      backgroundColor: AppTheme.mint,
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              group.store,
              style: const TextStyle(
                color: _ink,
                fontWeight: FontWeight.w700,
                fontSize: 18,
              ),
            ),
            Text(
              _fmt.format(group.purchasedAt.toLocal()),
              style: TextStyle(
                color: muted,
                fontWeight: FontWeight.w400,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
      body: ListenableBuilder(
        listenable: rates,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            _PurchaseHero(
              spent: spent,
              budget: budget,
              approx: listsSum,
              diff: diff,
              rates: rates,
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Text(
                  'Listas de esta compra',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  n == 1 ? '1 lista' : '$n listas',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: muted),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final h in group.histories)
              _HistoryListCard(
                history: h,
                storeName: group.store,
                rates: rates,
              ),
          ],
        ),
      ),
    );
  }
}

class _HistoryListCard extends StatefulWidget {
  const _HistoryListCard({
    required this.history,
    required this.storeName,
    required this.rates,
  });

  final PurchaseHistory history;
  final String storeName;
  final ExchangeRateService rates;

  @override
  State<_HistoryListCard> createState() => _HistoryListCardState();
}

class _HistoryListCardState extends State<_HistoryListCard> {
  Future<(String, int)>? _meta;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _meta ??= _load();
  }

  Future<(String, int)> _load() async {
    final repo = AppScope.of(context).repo;
    final h = widget.history;
    final list = h.shoppingListId == null
        ? null
        : await repo.getList(h.shoppingListId!);
    final items = await repo.historyItems(h.id);
    final listName = list?.name.trim();
    final title = (listName != null && listName.isNotEmpty)
        ? listName
        : (h.shoppingListId == null ? 'Movimientos' : 'Lista');
    return (title, items.length);
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final h = widget.history;
    final rates = widget.rates;
    return FutureBuilder<(String, int)>(
      future: _meta,
      builder: (context, snap) {
        final title = snap.data?.$1 ?? 'Lista';
        final count = snap.data?.$2 ?? 0;
        final countLabel = count == 1 ? '1 artículo' : '$count artículos';
        return SoftCard(
          onTap: () async {
            final items = await AppScope.of(context).repo.historyItems(h.id);
            if (!context.mounted) return;
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TicketPage(
                  history: h,
                  items: items,
                  listTitle: title,
                  storeName: widget.storeName,
                ),
              ),
            );
          },
          padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _iconWell,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.shopping_bag_outlined, color: _ink),
              ),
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
                    ),
                    const SizedBox(height: 2),
                    Text(
                      countLabel,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatUsd(h.total),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    rates.toBs(h.total) != null
                        ? formatBs(rates.toBs(h.total)!)
                        : '— Bs',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: muted),
                  ),
                ],
              ),
              Icon(Icons.chevron_right, color: muted),
            ],
          ),
        );
      },
    );
  }
}

class _PurchaseHero extends StatelessWidget {
  const _PurchaseHero({
    required this.spent,
    required this.budget,
    required this.approx,
    required this.diff,
    required this.rates,
  });

  final double spent;
  final double? budget;
  final double approx;
  final double? diff;
  final ExchangeRateService rates;

  @override
  Widget build(BuildContext context) {
    String signed(double v) {
      final abs = formatUsd(v.abs());
      if (v > 0) return '+$abs';
      if (v < 0) return '-$abs';
      return abs;
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _ink,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: _ink.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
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
                    const Text(
                      'Total gastado',
                      style: TextStyle(
                        color: _labelSoft,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      formatUsd(spent),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 28,
                        height: 1.1,
                        letterSpacing: -0.8,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      rates.toBs(spent) != null
                          ? formatBs(rates.toBs(spent)!)
                          : '— Bs',
                      style: const TextStyle(
                        color: _bsSoft,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                decoration: BoxDecoration(
                  color: _pillBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  budget == null
                      ? 'Presupuesto: —'
                      : 'Presupuesto: ${formatUsd(budget!)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: Colors.white.withValues(alpha: 0.18)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Gasto aprox: ${formatUsd(approx)}',
                  style: const TextStyle(
                    color: _bsSoft,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Text(
                diff == null
                    ? 'Diferencia: —'
                    : 'Diferencia: ${signed(diff!)}',
                style: const TextStyle(
                  color: _bsSoft,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class TicketPage extends StatelessWidget {
  const TicketPage({
    super.key,
    required this.history,
    required this.items,
    this.listTitle,
    this.storeName,
  });

  final PurchaseHistory history;
  final List<PurchaseHistoryItem> items;
  final String? listTitle;
  final String? storeName;

  static String _qtyLabel(double qty) {
    if (qty % 1 == 0) return qty.toStringAsFixed(0);
    return qty.toStringAsFixed(1).replaceAll('.', ',');
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('dd/MM/yyyy • hh:mm a');
    final store = storeName ?? HistoryPage.storeTitle(history);
    final title = listTitle?.trim();
    final heading = (title != null && title.isNotEmpty) ? title : store;
    final rates = AppScope.of(context).rates;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final meta = [
      if (title != null && title.isNotEmpty && title != store) store,
      dateFmt.format(history.purchasedAt.toLocal()),
    ].join(' • ');

    return Scaffold(
      backgroundColor: AppTheme.mint,
      appBar: AppBar(
        title: const Text(
          'Ticket',
          style: TextStyle(
            color: _ink,
            fontWeight: FontWeight.w700,
            fontSize: 20,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Imprimir / PDF',
            icon: const Icon(Icons.print_outlined, color: _ink),
            onPressed: () => _printPdf(context, heading),
          ),
          IconButton(
            tooltip: 'Reutilizar',
            icon: const Icon(Icons.replay, color: _ink),
            onPressed: () => _reuse(context),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: rates,
        builder: (context, _) {
          final showBs = rates.showTicketBs;
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppTheme.card,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [_cardShadow],
                      ),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: _iconWell,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.receipt_long_outlined,
                                        color: _ink,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            heading,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 16,
                                            ),
                                          ),
                                          if (meta.isNotEmpty) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              meta,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(color: muted),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                const _DashedDivider(),
                                const SizedBox(height: 12),
                                const Row(
                                  children: [
                                    Expanded(
                                      flex: 4,
                                      child: Text(
                                        'Artículo',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                        'Cant.',
                                        textAlign: TextAlign.end,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                        'P. unit',
                                        textAlign: TextAlign.end,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                        'Total',
                                        textAlign: TextAlign.end,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                for (final it in items)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 7,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          flex: 4,
                                          child: Text(
                                            it.name,
                                            style: const TextStyle(fontSize: 13),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 2,
                                          child: Text(
                                            '${_qtyLabel(it.quantity)} ${it.unitAbbr ?? 'un'}',
                                            textAlign: TextAlign.end,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: muted,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 2,
                                          child: Text(
                                            formatUsd(it.unitPrice ?? 0),
                                            textAlign: TextAlign.end,
                                            style: const TextStyle(fontSize: 12),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 2,
                                          child: Text(
                                            formatUsd(it.lineTotal ?? 0),
                                            textAlign: TextAlign.end,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                const SizedBox(height: 8),
                                const _DashedDivider(),
                                const SizedBox(height: 14),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Importe total',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const Spacer(),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          formatUsd(history.total),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 22,
                                          ),
                                        ),
                                        if (showBs &&
                                            rates.toBs(history.total) !=
                                                null) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            formatBs(
                                              rates.toBs(history.total)!,
                                            ),
                                            style: TextStyle(
                                              color: muted,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const _TicketSerratedEdge(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _ink,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: () => _printPdf(context, heading),
                      icon: const Icon(Icons.ios_share_outlined),
                      label: const Text(
                        'Compartir / Exportar PDF',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _reuse(BuildContext context) async {
    final scope = AppScope.of(context);
    final list = await scope.repo.reuseHistory(history.id);
    await scope.sync.syncNow();
    if (!context.mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ListDetailPage(listId: list.id, listName: list.name),
      ),
    );
  }

  Future<void> _printPdf(BuildContext context, String heading) async {
    final dateFmt = DateFormat('dd/MM/yyyy HH:mm');
    final store = storeName ?? HistoryPage.storeTitle(history);
    final rates = AppScope.of(context).rates;
    final showBs = rates.showTicketBs;
    String money(double usd) => moneySubtitle(rates, usd, showBs: showBs);
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              heading,
              style: pw.TextStyle(
                fontSize: 22,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            if (heading != store) pw.Text(store),
            pw.Text(dateFmt.format(history.purchasedAt.toLocal())),
            if (showBs && rates.usdToBs != null)
              pw.Text('Tasa BCV: 1 USD = ${formatBs(rates.usdToBs!)}'),
            pw.SizedBox(height: 16),
            pw.TableHelper.fromTextArray(
              headers: const ['Artículo', 'Cant.', 'P. unit', 'Total'],
              data: [
                for (final it in items)
                  [
                    it.name,
                    '${_qtyLabel(it.quantity)} ${it.unitAbbr ?? 'un'}',
                    money(it.unitPrice ?? 0),
                    money(it.lineTotal ?? 0),
                  ],
              ],
            ),
            pw.SizedBox(height: 12),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Text(
                'Importe total: ${money(history.total)}',
                style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) => doc.save());
  }
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(double.infinity, 1.5),
      painter: _DashedLinePainter(
        color: Colors.black.withValues(alpha: 0.15),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  _DashedLinePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    const dash = 6.0;
    const gap = 4.0;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0), Offset(x + dash, 0), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _TicketSerratedEdge extends StatelessWidget {
  const _TicketSerratedEdge();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 14,
      width: double.infinity,
      child: CustomPaint(
        painter: _SerratedPainter(color: AppTheme.mint),
      ),
    );
  }
}

class _SerratedPainter extends CustomPainter {
  _SerratedPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(0, 0);
    const tooth = 10.0;
    var x = 0.0;
    var down = true;
    while (x < size.width) {
      x += tooth / 2;
      path.lineTo(x.clamp(0, size.width), down ? size.height : 0);
      down = !down;
    }
    path
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
