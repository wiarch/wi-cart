import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_scope.dart';
import '../../services/exchange_rate_service.dart';
import '../../utils/calculator_math.dart';
import '../theme/app_theme.dart';
import 'money_text.dart';

/// Opens the Bs ↔ $ / € converter as a modal bottom sheet.
Future<void> showCalculatorSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _FxConverterSheet(),
  );
}

/// AppBar action that opens [showCalculatorSheet].
class CalculatorButton extends StatelessWidget {
  const CalculatorButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Convertidor Bs / \$',
      icon: const Icon(Icons.currency_exchange, color: Color(0xFF244B3C)),
      onPressed: () => showCalculatorSheet(context),
    );
  }
}

class _FxConverterSheet extends StatefulWidget {
  const _FxConverterSheet();

  @override
  State<_FxConverterSheet> createState() => _FxConverterSheetState();
}

class _FxConverterSheetState extends State<_FxConverterSheet> {
  FxRateSource _source = FxRateSource.bcv;
  FxInputSide _side = FxInputSide.bs;
  String _amount = '0';
  final _customCtrl = TextEditingController();
  bool _customSeeded = false;
  bool _refreshStarted = false;

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_refreshStarted) return;
    _refreshStarted = true;
    final rates = AppScope.of(context).rates;
    if (rates.usdOfficial == null || rates.eurToBs == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        rates.refresh();
      });
    }
  }

  void _seedCustom(ExchangeRateService rates) {
    if (_customSeeded) return;
    final seed = rates.usdManual ?? rates.usdOfficial ?? rates.usdToBs;
    if (seed != null) {
      _customCtrl.text = seed.toStringAsFixed(2);
      _customSeeded = true;
    }
  }

  double? _rate(ExchangeRateService rates) {
    switch (_source) {
      case FxRateSource.bcv:
        return rates.usdOfficial ?? rates.usdToBs;
      case FxRateSource.euro:
        return rates.eurToBs;
      case FxRateSource.custom:
        final v = double.tryParse(
          _customCtrl.text.trim().replaceAll(',', '.'),
        );
        if (v == null || v <= 0) return null;
        return v;
    }
  }

  String get _foreignLabel =>
      _source == FxRateSource.euro ? 'EUR' : 'USD';

  String get _foreignSymbol =>
      _source == FxRateSource.euro ? '€' : '\$';

  void _tap(VoidCallback action) => setState(action);

  @override
  Widget build(BuildContext context) {
    final rates = AppScope.of(context).rates;
    return ListenableBuilder(
      listenable: rates,
      builder: (context, _) {
        _seedCustom(rates);
        final bottom = MediaQuery.paddingOf(context).bottom;
        final rate = _rate(rates);
        final amount = double.tryParse(_amount) ?? 0;
        final result = rate == null
            ? null
            : FxConverter.convert(
                amount: amount,
                rate: rate,
                fromBs: _side == FxInputSide.bs,
              );
        final muted = Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            );

        return Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 12 + bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Convertidor Bs / $_foreignSymbol',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppTheme.ink700,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 10),
              SegmentedButton<FxRateSource>(
                segments: const [
                  ButtonSegment(
                    value: FxRateSource.bcv,
                    label: Text('BCV'),
                  ),
                  ButtonSegment(
                    value: FxRateSource.euro,
                    label: Text('Euro'),
                  ),
                  ButtonSegment(
                    value: FxRateSource.custom,
                    label: Text('Personalizado'),
                  ),
                ],
                selected: {_source},
                onSelectionChanged: (s) => setState(() {
                  _source = s.first;
                  if (_source != FxRateSource.euro &&
                      _source != FxRateSource.custom) {
                    // keep side
                  }
                }),
              ),
              const SizedBox(height: 10),
              if (_source == FxRateSource.custom)
                TextField(
                  controller: _customCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Tasa (Bs por 1 USD)',
                    suffixText: 'Bs',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                )
              else
                Text(
                  rate == null
                      ? (_source == FxRateSource.euro
                          ? 'Sin tasa Euro. Actívala o refresca BCV en Presupuesto.'
                          : 'Sin tasa BCV. Abre Presupuesto o espera la sync.')
                      : '1 $_foreignLabel = ${formatBs(rate)}'
                          '${rates.effectiveDate != null ? ' · ${rates.effectiveDate}' : ''}',
                  style: muted,
                ),
              const SizedBox(height: 12),
              SegmentedButton<FxInputSide>(
                segments: [
                  const ButtonSegment(
                    value: FxInputSide.bs,
                    label: Text('Bs →'),
                  ),
                  ButtonSegment(
                    value: FxInputSide.foreign,
                    label: Text('$_foreignSymbol → Bs'),
                  ),
                ],
                selected: {_side},
                onSelectionChanged: (s) => setState(() => _side = s.first),
              ),
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: AppTheme.mint,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _side == FxInputSide.bs
                          ? 'Bs ${_amount}'
                          : '$_foreignSymbol $_amount',
                      style: const TextStyle(
                        color: AppTheme.ink700,
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        result == null
                            ? '—'
                            : (_side == FxInputSide.bs
                                ? (_source == FxRateSource.euro
                                    ? formatEur(result)
                                    : formatUsd(result))
                                : formatBs(result)),
                        maxLines: 1,
                        style: const TextStyle(
                          color: AppTheme.ink700,
                          fontSize: 32,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _pad(),
            ],
          ),
        );
      },
    );
  }

  Widget _pad() {
    const gap = 8.0;
    Widget cell(Widget child, {int flex = 1}) => Expanded(
          flex: flex,
          child: Padding(
            padding: const EdgeInsets.all(gap / 2),
            child: child,
          ),
        );
    Widget row(List<Widget> kids) => Row(children: kids);
    return Column(
      children: [
        row([
          cell(_key('C',
              onTap: () => _tap(() => _amount = '0'), tone: _KeyTone.muted)),
          cell(_key('⌫',
              onTap: () =>
                  _tap(() => _amount = FxConverter.backspace(_amount)),
              tone: _KeyTone.muted)),
          cell(_key(
            _side == FxInputSide.bs ? _foreignSymbol : 'Bs',
            onTap: () => _tap(() {
              _side = _side == FxInputSide.bs
                  ? FxInputSide.foreign
                  : FxInputSide.bs;
            }),
            tone: _KeyTone.op,
          )),
        ]),
        row([
          cell(_key('7',
              onTap: () => _tap(
                  () => _amount = FxConverter.appendDigit(_amount, '7')))),
          cell(_key('8',
              onTap: () => _tap(
                  () => _amount = FxConverter.appendDigit(_amount, '8')))),
          cell(_key('9',
              onTap: () => _tap(
                  () => _amount = FxConverter.appendDigit(_amount, '9')))),
        ]),
        row([
          cell(_key('4',
              onTap: () => _tap(
                  () => _amount = FxConverter.appendDigit(_amount, '4')))),
          cell(_key('5',
              onTap: () => _tap(
                  () => _amount = FxConverter.appendDigit(_amount, '5')))),
          cell(_key('6',
              onTap: () => _tap(
                  () => _amount = FxConverter.appendDigit(_amount, '6')))),
        ]),
        row([
          cell(_key('1',
              onTap: () => _tap(
                  () => _amount = FxConverter.appendDigit(_amount, '1')))),
          cell(_key('2',
              onTap: () => _tap(
                  () => _amount = FxConverter.appendDigit(_amount, '2')))),
          cell(_key('3',
              onTap: () => _tap(
                  () => _amount = FxConverter.appendDigit(_amount, '3')))),
        ]),
        row([
          cell(
            _key('0',
                onTap: () => _tap(
                    () => _amount = FxConverter.appendDigit(_amount, '0'))),
            flex: 2,
          ),
          cell(_key('.',
              onTap: () =>
                  _tap(() => _amount = FxConverter.appendDecimal(_amount)))),
        ]),
      ],
    );
  }

  Widget _key(
    String label, {
    required VoidCallback onTap,
    _KeyTone tone = _KeyTone.digit,
  }) {
    final Color bg;
    final Color fg;
    switch (tone) {
      case _KeyTone.op:
        bg = AppTheme.sage.withValues(alpha: 0.45);
        fg = AppTheme.ink700;
      case _KeyTone.muted:
        bg = AppTheme.cream;
        fg = AppTheme.ink700;
      case _KeyTone.digit:
        bg = AppTheme.card;
        fg = AppTheme.ink700;
    }
    return SizedBox(
      height: 52,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _KeyTone { digit, op, muted }
