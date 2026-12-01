import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../app_scope.dart';
import '../../data/database.dart';
import '../lists/list_detail_page.dart';
import '../widgets/money_text.dart';
import '../widgets/soft_card.dart';
import '../widgets/sync_badge.dart';

enum _DateFilter { all, today, month, day }

class _HistoryGroup {
  _HistoryGroup({
    required this.store,
    required this.purchasedAt,
    required this.histories,
  });

  final String store;
  final DateTime purchasedAt;
  final List<PurchaseHistory> histories;

  double get total =>
      histories.fold<double>(0, (s, h) => s + h.total);
}

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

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
  static final _fmt = DateFormat('dd/MM/yyyy HH:mm');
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

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repo;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Historial'),
        actions: const [SyncBadge()],
      ),
      body: StreamBuilder<List<PurchaseHistory>>(
        stream: repo.watchHistory(),
        builder: (context, snap) {
          final all = snap.data ?? [];
          if (all.isEmpty) {
            return const Center(child: Text('Sin compras finalizadas'));
          }

          final stores = all.map(HistoryPage.storeTitle).toSet().toList()
            ..sort();
          final groups = HistoryPage.groupSessions(_applyFilters(all));

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Tienda',
                          border: OutlineInputBorder(),
                          isDense: true,
                          contentPadding:
                              EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        ),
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
                                  child:
                                      Text(s, overflow: TextOverflow.ellipsis),
                                ),
                            ],
                            onChanged: (v) => setState(() => _store = v),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Fecha',
                          border: OutlineInputBorder(),
                          isDense: true,
                          contentPadding:
                              EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        ),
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
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(0, 4, 0, 24),
                        itemCount: groups.length,
                        itemBuilder: (context, i) {
                          final g = groups[i];
                          final rates = AppScope.of(context).rates;
                          final listsLabel = g.histories.length == 1
                              ? '1 lista'
                              : '${g.histories.length} listas';
                          return SoftCard(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => HistoryListsPage(group: g),
                              ),
                            ),
                            padding:
                                const EdgeInsets.fromLTRB(16, 14, 12, 14),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        g.store,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 15,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      ListenableBuilder(
                                        listenable: rates,
                                        builder: (_, __) => Text(
                                          '${_fmt.format(g.purchasedAt.toLocal())} · $listsLabel · ${moneySubtitle(rates, g.total)}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.chevron_right),
                              ],
                            ),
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

class HistoryListsPage extends StatelessWidget {
  const HistoryListsPage({super.key, required this.group});

  final _HistoryGroup group;

  static final _fmt = DateFormat('dd/MM/yyyy HH:mm');

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).repo;
    final rates = AppScope.of(context).rates;
    final first = group.histories.first;
    final budget = first.budgetUsd;
    final listsSum = group.total;
    final spent = first.sessionSpentUsd ?? listsSum;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Scaffold(
      appBar: AppBar(
        title: Text(group.store),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Text(
              _fmt.format(group.purchasedAt.toLocal()),
              style: theme.textTheme.bodyMedium?.copyWith(
                    color: muted,
                  ),
            ),
          ),
          SoftCard(
            padding: const EdgeInsets.all(16),
            child: ListenableBuilder(
              listenable: rates,
              builder: (_, __) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Resumen de la compra',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Presupuesto asignado',
                                style: theme.textTheme.labelMedium),
                            const SizedBox(height: 2),
                            if (budget == null)
                              Text('—', style: theme.textTheme.titleMedium)
                            else
                              MoneyText(
                                budget,
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Total gastado',
                              textAlign: TextAlign.end,
                              style: theme.textTheme.labelMedium,
                            ),
                            const SizedBox(height: 2),
                            MoneyText(
                              spent,
                              textAlign: TextAlign.end,
                              style: theme.textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  Text(
                    'Total de gasto aprox',
                    style: theme.textTheme.labelMedium?.copyWith(color: muted),
                  ),
                  const SizedBox(height: 2),
                  MoneyText(
                    listsSum,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
          for (final h in group.histories)
            FutureBuilder<ShoppingList?>(
              future: h.shoppingListId == null
                  ? Future.value(null)
                  : repo.getList(h.shoppingListId!),
              builder: (context, snap) {
                final listName = snap.data?.name.trim();
                final title = (listName != null && listName.isNotEmpty)
                    ? listName
                    : (h.shoppingListId == null ? 'Movimientos' : 'Lista');
                final rates = AppScope.of(context).rates;
                return SoftCard(
                  onTap: () async {
                    final items = await repo.historyItems(h.id);
                    if (!context.mounted) return;
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TicketPage(
                          history: h,
                          items: items,
                          listTitle: title,
                        ),
                      ),
                    );
                  },
                  padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            ListenableBuilder(
                              listenable: rates,
                              builder: (_, __) => Text(
                                moneySubtitle(rates, h.total),
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                );
              },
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
  });

  final PurchaseHistory history;
  final List<PurchaseHistoryItem> items;
  final String? listTitle;

  static String _qtyLabel(double qty) {
    if (qty % 1 == 0) return qty.toStringAsFixed(0);
    return qty.toStringAsFixed(1).replaceAll('.', ',');
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('dd/MM/yyyy HH:mm');
    final store = HistoryPage.storeTitle(history);
    final title = listTitle?.trim();
    final heading = (title != null && title.isNotEmpty) ? title : store;
    final rates = AppScope.of(context).rates;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ticket'),
        actions: [
          IconButton(
            tooltip: 'Imprimir / PDF',
            icon: const Icon(Icons.print_outlined),
            onPressed: () => _printPdf(context, heading),
          ),
          IconButton(
            tooltip: 'Reutilizar',
            icon: const Icon(Icons.replay),
            onPressed: () => _reuse(context),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: rates,
        builder: (context, _) {
          final showBs = rates.showTicketBs;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(heading, style: Theme.of(context).textTheme.headlineSmall),
              if (title != null && title.isNotEmpty && title != store)
                Text(
                  store,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              Text(
                dateFmt.format(history.purchasedAt.toLocal()),
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 20),
              const Row(
                children: [
                  Expanded(
                      flex: 4,
                      child: Text('Artículo',
                          style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(
                      flex: 3,
                      child: Text('Cantidad',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(
                      flex: 2,
                      child: Text('P. unit',
                          textAlign: TextAlign.end,
                          style: TextStyle(fontWeight: FontWeight.bold))),
                  Expanded(
                      flex: 2,
                      child: Text('Total',
                          textAlign: TextAlign.end,
                          style: TextStyle(fontWeight: FontWeight.bold))),
                ],
              ),
              const Divider(),
              ...items.map((it) {
                final abbr = it.unitAbbr ?? 'un';
                final unit = it.unitPrice ?? 0;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(flex: 4, child: Text(it.name)),
                      Expanded(
                        flex: 3,
                        child: Text('${_qtyLabel(it.quantity)} $abbr',
                            textAlign: TextAlign.center),
                      ),
                      Expanded(
                        flex: 2,
                        child: MoneyText(
                          unit,
                          compact: true,
                          showBs: showBs,
                          textAlign: TextAlign.end,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: MoneyText(
                          it.lineTotal ?? 0,
                          compact: true,
                          showBs: showBs,
                          textAlign: TextAlign.end,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const Divider(thickness: 2),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Importe total',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const Spacer(),
                  MoneyText(
                    history.total,
                    showBs: showBs,
                    textAlign: TextAlign.end,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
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
    final store = HistoryPage.storeTitle(history);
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
            pw.Text(heading,
                style:
                    pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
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
                    fontSize: 14, fontWeight: pw.FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) => doc.save());
  }
}
