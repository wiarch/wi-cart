import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../app_scope.dart';
import '../../data/database.dart';
import '../../services/store_budgets.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/money_text.dart';

class _HistoryDraft {
  _HistoryDraft({
    required this.purchasedAt,
    required this.spentUsd,
    required this.budgetUsd,
  });

  final DateTime purchasedAt;
  final double spentUsd;
  final double? budgetUsd;
}

/// Modal: date + real spent (Bs/$ live), then confirm that clears store budget.
Future<bool> runSaveStoreHistoryFlow(
  BuildContext context, {
  required Store store,
  required double cartTotalUsd,
}) async {
  final draft = await _askHistoryDetails(
    context,
    store: store,
    cartTotalUsd: cartTotalUsd,
  );
  if (draft == null || !context.mounted) return false;

  final ok = await confirmDialog(
    context,
    title: 'Crear historial',
    message:
        'Se guardará el historial de ${store.name}, se vaciará el carrito '
        '(los ítems vuelven a la lista) y se reiniciará el presupuesto '
        'de esta tienda a cero. ¿Continuar?',
    confirm: 'Crear y reiniciar',
  );
  if (ok != true || !context.mounted) return false;

  final scope = AppScope.of(context);
  try {
    await scope.repo.saveCartHistory(
      storeId: store.id,
      storeLocation: store.name,
      purchasedAt: draft.purchasedAt,
      budgetUsd: draft.budgetUsd,
      sessionSpentUsd: draft.spentUsd,
    );
    await StoreBudgets.clear(store.id);
    await scope.sync.syncNow();
    if (!context.mounted) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Historial de ${store.name} guardado')),
    );
    return true;
  } on StateError {
    if (!context.mounted) return false;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('El carrito de esta tienda está vacío')),
    );
    return false;
  }
}

Future<_HistoryDraft?> _askHistoryDetails(
  BuildContext context, {
  required Store store,
  required double cartTotalUsd,
}) async {
  final rates = AppScope.of(context).rates;
  final rate = rates.usdToBs;
  final budget = await StoreBudgets.get(store.id);
  if (!context.mounted) return null;

  var purchasedAt = DateTime.now();
  final dateFmt = DateFormat('dd/MM/yyyy HH:mm');
  final dateCtrl = TextEditingController(text: dateFmt.format(purchasedAt));
  final amountCtrl = TextEditingController(
    text: cartTotalUsd > 0 ? cartTotalUsd.toStringAsFixed(2) : '',
  );
  var inBs = false;

  return showDialog<_HistoryDraft>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) {
        final raw = double.tryParse(amountCtrl.text.replaceAll(',', '.'));
        double? spentUsd;
        double? approx;
        if (raw != null && raw > 0) {
          if (inBs) {
            spentUsd = rate == null || rate <= 0 ? null : raw / rate;
            approx = spentUsd;
          } else {
            spentUsd = raw;
            approx = rate == null ? null : raw * rate;
          }
        }

        return AppAlertDialog(
          title: 'Datos del historial',
          confirmLabel: 'Continuar',
          onCancel: () => Navigator.pop(ctx),
          onConfirm: () {
            final usd = spentUsd;
            if (usd == null) return;
            Navigator.pop(
              ctx,
              _HistoryDraft(
                purchasedAt: purchasedAt,
                spentUsd: usd,
                budgetUsd: budget,
              ),
            );
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: dateCtrl,
                readOnly: true,
                decoration: const InputDecoration(
                  labelText: 'Fecha',
                  suffixIcon: Icon(Icons.calendar_today_outlined),
                ),
                onTap: () async {
                  final day = await showDatePicker(
                    context: ctx,
                    initialDate: purchasedAt,
                    firstDate: DateTime(purchasedAt.year - 5),
                    lastDate: DateTime(purchasedAt.year + 1),
                  );
                  if (day == null || !ctx.mounted) return;
                  final time = await showTimePicker(
                    context: ctx,
                    initialTime: TimeOfDay.fromDateTime(purchasedAt),
                  );
                  if (!ctx.mounted) return;
                  setD(() {
                    purchasedAt = DateTime(
                      day.year,
                      day.month,
                      day.day,
                      time?.hour ?? purchasedAt.hour,
                      time?.minute ?? purchasedAt.minute,
                    );
                    dateCtrl.text = dateFmt.format(purchasedAt);
                  });
                },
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
                            double.tryParse(amountCtrl.text.replaceAll(',', '.'));
                        if (v != null) {
                          amountCtrl.text = (inBs ? v / rate : v * rate)
                              .toStringAsFixed(2);
                        }
                        setD(() => inBs = s.first);
                      },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                decoration: InputDecoration(
                  labelText: inBs
                      ? 'Monto real gastado (Bs)'
                      : 'Monto real gastado (USD)',
                ),
                onChanged: (_) => setD(() {}),
              ),
              if (approx != null) ...[
                const SizedBox(height: 8),
                Text(
                  inBs
                      ? '≈ ${formatUsd(approx)}'
                      : '≈ ${formatBs(approx)}',
                  style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                        color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                      ),
                ),
              ] else if (rate == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Sin tasa BCV: escribe el monto en USD',
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          color: Theme.of(ctx).colorScheme.error,
                        ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}
