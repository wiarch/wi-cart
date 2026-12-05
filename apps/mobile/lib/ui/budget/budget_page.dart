import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app_scope.dart';
import '../../data/database.dart';
import '../../services/exchange_rate_service.dart';
import '../../services/store_budgets.dart';
import '../../utils/spend_math.dart';
import '../../utils/streams.dart';
import '../theme/app_theme.dart';
import '../widgets/app_menu.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/money_text.dart';

typedef _Snap = (
  List<PurchaseHistory>,
  List<ShoppingList>,
  List<ListItem>,
  List<BudgetMovement>,
  List<Store>,
);

const _ink = Color(0xFF244B3C);
const _labelSoft = Color(0xCCFFFFFF);
const _bsSoft = Color(0xB3FFFFFF);
const _pillBg = Color(0x24FFFFFF);
const _cardShadow = BoxShadow(
  color: Color(0x0A000000),
  blurRadius: 8,
  offset: Offset(0, 2),
);
const _rowDivider = Color(0x0F000000);

/// Per-store purchase budgets vs. spent this month and cart of active lists.
/// Budgets live in SharedPreferences keyed by store id (USD).
class BudgetPage extends StatefulWidget {
  const BudgetPage({super.key, this.onLogout});

  final VoidCallback? onLogout;

  /// Legacy global key — no longer written; kept for old installs.
  static const prefKey = 'monthly_budget_usd';

  @override
  State<BudgetPage> createState() => _BudgetPageState();
}

class _BudgetPageState extends State<BudgetPage> {
  Map<String, double> _budgets = {};
  String? _budgetStoreKey;
  Stream<_Snap>? _stream;
  final _rateCtrl = TextEditingController();
  bool _rateSeeded = false;
  static final _dateFmt = DateFormat('dd/MM HH:mm');

  double? get _budgetUsd {
    if (_budgets.isEmpty) return null;
    return _budgets.values.fold<double>(0, (s, v) => s + v);
  }

  @override
  void dispose() {
    _rateCtrl.dispose();
    super.dispose();
  }

  Future<void> _reloadBudgets(List<Store> stores) async {
    final map = await StoreBudgets.getMany(stores.map((s) => s.id));
    if (mounted) setState(() => _budgets = map);
  }

  Future<void> _editBudget(List<Store> stores) async {
    if (stores.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Crea una tienda antes de asignar presupuesto'),
        ),
      );
      return;
    }
    final rates = AppScope.of(context).rates;
    final rate = rates.usdToBs;
    final initial = _budgetUsd;
    final ctrl = TextEditingController(text: initial?.toStringAsFixed(2) ?? '');
    var inBs = false;
    final selected = <String>{
      for (final s in stores)
        if (_budgets.containsKey(s.id)) s.id,
    };
    if (selected.isEmpty) {
      selected.addAll(stores.map((s) => s.id));
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AppAlertDialog(
          title: 'Presupuesto por tienda',
          confirmLabel: 'Guardar',
          onCancel: () => Navigator.pop(ctx, false),
          onConfirm: () => Navigator.pop(ctx, true),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('USD')),
                  ButtonSegment(value: true, label: Text('Bs')),
                ],
                selected: {inBs},
                onSelectionChanged: rate == null
                    ? null
                    : (s) {
                        final v =
                            double.tryParse(ctrl.text.replaceAll(',', '.'));
                        if (v != null) {
                          ctrl.text = (inBs ? v / rate : v * rate)
                              .toStringAsFixed(2);
                        }
                        setD(() => inBs = s.first);
                      },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: inBs ? 'Monto (Bs)' : 'Monto (USD)',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Asignar a tiendas',
                style: Theme.of(ctx).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final s in stores)
                        CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: selected.contains(s.id),
                          title: Text(s.name),
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: (v) => setD(() {
                            if (v == true) {
                              selected.add(s.id);
                            } else {
                              selected.remove(s.id);
                            }
                          }),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true) return;
    if (selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Elige al menos una tienda')),
      );
      return;
    }
    final v = double.tryParse(ctrl.text.replaceAll(',', '.'));
    if (v == null || v <= 0) {
      await StoreBudgets.setMany(selected, null);
      await _reloadBudgets(stores);
      return;
    }
    final usd = inBs ? (rate == null ? null : v / rate) : v;
    await StoreBudgets.setMany(selected, usd);
    await _reloadBudgets(stores);
  }

  Future<void> _saveRate(ExchangeRateService rates) async {
    final v = double.tryParse(_rateCtrl.text.replaceAll(',', '.'));
    await rates.setManualUsdToBs(v);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            v == null
                ? 'Tasa oficial BCV restablecida'
                : 'Tasa manual guardada',
          ),
        ),
      );
    }
  }

  Future<void> _useOfficial(ExchangeRateService rates) async {
    await rates.setManualUsdToBs(null);
    _rateCtrl.text = rates.usdToBs?.toStringAsFixed(2) ?? '';
  }

  void _seedRate(ExchangeRateService rates) {
    if (!_rateSeeded && rates.usdToBs != null) {
      _rateSeeded = true;
      _rateCtrl.text = rates.usdToBs!.toStringAsFixed(2);
    } else if (rates.usdToBs != null && _rateCtrl.text.trim().isEmpty) {
      _rateCtrl.text = rates.usdToBs!.toStringAsFixed(2);
    }
  }

  void _openRateSheet(ExchangeRateService rates) {
    _seedRate(rates);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 8,
            bottom: MediaQuery.viewInsetsOf(ctx).bottom + 20,
          ),
          child: ListenableBuilder(
            listenable: rates,
            builder: (ctx, _) {
              final theme = Theme.of(ctx);
              final muted = theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              );
              final isManual = rates.usdManual != null;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  Text(
                    'Tasa de cambio (Bs por USD)',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    rates.usdOfficial == null
                        ? 'BCV oficial: sin datos (usa Configuración > Actualizar)'
                        : 'BCV oficial: ${rates.usdOfficial!.toStringAsFixed(2)}'
                            '${isManual ? ' · manual activa' : ''}',
                    style: muted,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _rateCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Tasa (editable)',
                      suffixText: 'Bs',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: rates.usdOfficial == null
                              ? null
                              : () async {
                                  await _useOfficial(rates);
                                  if (ctx.mounted) setState(() {});
                                },
                          child: const Text('Usar BCV'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: () async {
                            await _saveRate(rates);
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                          child: const Text('Guardar tasa'),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final repo = scope.repo;
    final rates = scope.rates;
    _stream ??= combineLatest2(
      combineLatest4(
        repo.watchHistory(),
        repo.watchActiveLists(),
        repo.watchAllItems(),
        repo.watchBudgetMovements(),
        (
          List<PurchaseHistory> h,
          List<ShoppingList> l,
          List<ListItem> i,
          List<BudgetMovement> m,
        ) =>
            (h, l, i, m),
      ),
      repo.watchStores(),
      (x, List<Store> stores) => (x.$1, x.$2, x.$3, x.$4, stores),
    );
    _seedRate(rates);

    return Scaffold(
      backgroundColor: AppTheme.mint,
      appBar: AppBar(
        title: const Text(
          'Presupuesto',
          style: TextStyle(
            color: _ink,
            fontWeight: FontWeight.w600,
            fontSize: 20,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Editar tasa de cambio',
            icon: const Icon(Icons.edit_outlined, color: _ink),
            onPressed: () => _openRateSheet(rates),
          ),
          AppMenuButton(onLogout: widget.onLogout, gearIcon: true),
        ],
      ),
      body: ListenableBuilder(
        listenable: rates,
        builder: (context, _) => StreamBuilder<_Snap>(
          stream: _stream,
          builder: (context, snap) {
            if (snap.hasError) {
              return Center(child: Text('Error: ${snap.error}'));
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final (history, lists, items, movements, stores) = snap.data!;
            final storeKey = stores.map((s) => s.id).join(',');
            if (storeKey != _budgetStoreKey) {
              _budgetStoreKey = storeKey;
              unawaited(_reloadBudgets(stores));
            }
            final now = DateTime.now();
            final monthStart = DateTime(now.year, now.month);
            final monthEnd = DateTime(now.year, now.month + 1);
            bool inMonth(DateTime d) {
              final local = d.toLocal();
              return !local.isBefore(monthStart) && local.isBefore(monthEnd);
            }

            final thisMonth =
                history.where((h) => inMonth(h.purchasedAt)).toList();
            final monthMoves =
                movements.where((m) => inMonth(m.occurredAt)).toList();
            // Only finalized list purchases. saveCartHistory snapshots keep
            // cart/extras live and must not also reduce Disponible.
            final spent = thisMonth
                .where((h) => h.shoppingListId != null)
                .fold<double>(0, (s, h) => s + h.total);
            final extras =
                monthMoves.fold<double>(0, (s, m) => s + m.amountUsd);
            final activeIds = lists.map((l) => l.id).toSet();
            final inCart = items
                .where(
                  (i) =>
                      i.status == 'in_cart' &&
                      activeIds.contains(i.shoppingListId),
                )
                .fold<double>(0, (s, i) => s + itemCost(i));

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                ..._budgetBody(
                  context,
                  rates,
                  stores,
                  spent,
                  extras,
                  inCart,
                  thisMonth,
                  monthMoves,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _editMovement(BudgetMovement? existing) async {
    final rates = AppScope.of(context).rates;
    final rate = rates.usdToBs;
    final ctrl = TextEditingController(
      text: existing?.amountUsd.toStringAsFixed(2) ?? '',
    );
    final labelCtrl = TextEditingController(text: existing?.label ?? '');
    var inBs = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AppAlertDialog(
          title: existing == null ? 'Nuevo movimiento' : 'Editar movimiento',
          confirmLabel: 'Guardar',
          onCancel: () => Navigator.pop(ctx, false),
          onConfirm: () => Navigator.pop(ctx, true),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: labelCtrl,
                decoration: const InputDecoration(labelText: 'Concepto'),
              ),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('USD')),
                  ButtonSegment(value: true, label: Text('Bs')),
                ],
                selected: {inBs},
                onSelectionChanged: rate == null
                    ? null
                    : (s) {
                        final v =
                            double.tryParse(ctrl.text.replaceAll(',', '.'));
                        if (v != null) {
                          ctrl.text = (inBs ? v / rate : v * rate)
                              .toStringAsFixed(2);
                        }
                        setD(() => inBs = s.first);
                      },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: inBs ? 'Monto (Bs)' : 'Monto (USD)',
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final label = labelCtrl.text.trim();
    final v = double.tryParse(ctrl.text.replaceAll(',', '.'));
    if (label.isEmpty || v == null || v <= 0) return;
    final usd = inBs ? (rate == null ? null : v / rate) : v;
    if (usd == null) return;
    final repo = AppScope.of(context).repo;
    if (existing == null) {
      await repo.addBudgetMovement(label: label, amountUsd: usd);
    } else {
      await repo.updateBudgetMovement(
        existing.id,
        label: label,
        amountUsd: usd,
      );
    }
  }

  Future<void> _deleteMovement(BudgetMovement m) async {
    final ok = await confirmDialog(
      context,
      title: 'Eliminar movimiento',
      message: '¿Eliminar "${m.label}"?',
    );
    if (ok != true || !mounted) return;
    await AppScope.of(context).repo.deleteBudgetMovement(m.id);
  }

  List<Widget> _budgetBody(
    BuildContext context,
    ExchangeRateService rates,
    List<Store> stores,
    double spent,
    double extras,
    double inCart,
    List<PurchaseHistory> thisMonth,
    List<BudgetMovement> monthMoves,
  ) {
    final theme = Theme.of(context);
    final budget = _budgetUsd;
    final totalGasto = spent + extras + inCart;
    final available = budget == null
        ? 0.0
        : budgetAvailable(
            budget: budget,
            spent: spent,
            extras: extras,
            inCart: inCart,
          );
    final assigned = stores.where((s) => _budgets.containsKey(s.id)).toList();
    final storeNames = assigned.map((s) => s.name).join(', ');

    if (budget == null) {
      return [
        _HeroCard(
          available: 0,
          rates: rates,
          totalGasto: totalGasto,
          budgetTotal: 0,
          progress: 0,
          onRateTap: () => _openRateSheet(rates),
        ),
        const SizedBox(height: 16),
        _WhiteCard(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(
                  'Define un presupuesto por tienda',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => _editBudget(stores),
                  child: const Text('Definir monto'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _movementsCard(context, monthMoves),
        const SizedBox(height: 16),
        _purchasesCard(context, thisMonth),
      ];
    }

    final progress = budget <= 0
        ? 0.0
        : (totalGasto / budget).clamp(0.0, 1.0).toDouble();

    return [
      _HeroCard(
        available: available,
        rates: rates,
        totalGasto: totalGasto,
        budgetTotal: budget,
        progress: progress,
        onRateTap: () => _openRateSheet(rates),
      ),
      const SizedBox(height: 16),
      _WhiteCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Desglose del mes',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Editar presupuesto',
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    onPressed: () => _editBudget(stores),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, thickness: 1, color: _rowDivider),
            _BreakdownRow(
              title: 'Presupuesto por tienda',
              subtitle: storeNames.isEmpty ? 'Sin tiendas' : storeNames,
              usd: budget,
              rates: rates,
            ),
            const Divider(height: 1, thickness: 1, indent: 16, color: _rowDivider),
            _BreakdownRow(
              title: 'Movimientos extra',
              usd: extras,
              rates: rates,
            ),
            const Divider(height: 1, thickness: 1, indent: 16, color: _rowDivider),
            _BreakdownRow(
              title: 'En carrito (listas activas)',
              usd: inCart,
              rates: rates,
            ),
            const Divider(height: 1, thickness: 1, indent: 16, color: _rowDivider),
            _BreakdownRow(
              title: 'Total gastado',
              usd: totalGasto,
              rates: rates,
              bold: true,
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _movementsCard(context, monthMoves),
      const SizedBox(height: 16),
      _purchasesCard(context, thisMonth),
    ];
  }

  Widget _movementsCard(
    BuildContext context,
    List<BudgetMovement> monthMoves,
  ) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return _WhiteCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Movimientos adicionales',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _editMovement(null),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Agregar'),
                ),
              ],
            ),
            if (monthMoves.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 4, 8, 8),
                child: Text(
                  'Sin gastos extra este mes',
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              )
            else
              for (final m in monthMoves)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: () => _editMovement(m),
                  title: Text(m.label),
                  subtitle: Text(
                    '${_dateFmt.format(m.occurredAt.toLocal())} · toca para editar',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MoneyText(
                        m.amountUsd,
                        compact: true,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Eliminar',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _deleteMovement(m),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Widget _purchasesCard(
    BuildContext context,
    List<PurchaseHistory> thisMonth,
  ) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return _WhiteCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Compras de este mes',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            if (thisMonth.isEmpty)
              Text(
                'Sin compras finalizadas',
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              )
            else
              for (final h in thisMonth)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    [
                      if ((h.storeLocation ?? '').trim().isNotEmpty)
                        h.storeLocation!,
                      _dateFmt.format(h.purchasedAt.toLocal()),
                    ].join(' · '),
                  ),
                  trailing: MoneyText(
                    h.total,
                    compact: true,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _WhiteCard extends StatelessWidget {
  const _WhiteCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [_cardShadow],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: child,
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.available,
    required this.rates,
    required this.totalGasto,
    required this.budgetTotal,
    required this.progress,
    required this.onRateTap,
  });

  final double available;
  final ExchangeRateService rates;
  final double totalGasto;
  final double budgetTotal;
  final double progress;
  final VoidCallback onRateTap;

  @override
  Widget build(BuildContext context) {
    final rate = rates.usdToBs;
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
                      'Disponible',
                      style: TextStyle(
                        color: _labelSoft,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      formatUsd(available),
                      style: TextStyle(
                        color: available < 0
                            ? const Color(0xFFFFCDD2)
                            : Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 28,
                        height: 1.1,
                        letterSpacing: -0.8,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      rates.toBs(available) != null
                          ? formatBs(rates.toBs(available)!)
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
              const SizedBox(width: 8),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: onRateTap,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
                    decoration: BoxDecoration(
                      color: _pillBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          rate != null
                              ? 'Tasa: ${formatBs(rate)}'
                              : 'Tasa: —',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.edit, size: 13, color: Colors.white),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: Colors.white.withValues(alpha: 0.18),
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Gastado: ${formatUsd(totalGasto)}',
                  style: const TextStyle(
                    color: _bsSoft,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Text(
                'Presupuesto total: ${formatUsd(budgetTotal)}',
                style: const TextStyle(
                  color: _bsSoft,
                  fontSize: 11,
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

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.title,
    required this.usd,
    required this.rates,
    this.subtitle,
    this.bold = false,
  });

  final String title;
  final String? subtitle;
  final double usd;
  final ExchangeRateService rates;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: bold ? FontWeight.w600 : FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      color: muted,
                      fontSize: 12,
                      height: 1.25,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatUsd(usd),
                style: TextStyle(
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                rates.toBs(usd) != null
                    ? formatBs(rates.toBs(usd)!)
                    : '— Bs',
                style: TextStyle(color: muted, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
