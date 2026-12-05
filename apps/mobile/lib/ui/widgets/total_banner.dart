import 'package:flutter/material.dart';

import '../../app_scope.dart';
import 'money_text.dart';

const _heroBg = Color(0xFF244B3C);
const _labelSoft = Color(0xCCFFFFFF);
const _bsSoft = Color(0xB3FFFFFF);
const _pillBg = Color(0x24FFFFFF);

/// Dark hero summary for the stores overview: cart total + BCV rate pill.
class TotalBanner extends StatelessWidget {
  const TotalBanner({
    super.key,
    required this.title,
    required this.total,
    required this.cart,
  });

  /// Label for the optional list-total block (preference-gated).
  final String title;
  final double total;
  final double cart;

  @override
  Widget build(BuildContext context) {
    final rates = AppScope.of(context).rates;
    return ListenableBuilder(
      listenable: rates,
      builder: (context, _) {
        final showTotal = rates.showListGrandTotal;
        final rate = rates.usdToBs;
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          padding: const EdgeInsets.fromLTRB(18, 16, 14, 18),
          decoration: BoxDecoration(
            color: _heroBg,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: _heroBg.withValues(alpha: 0.28),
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
                          'En carrito',
                          style: TextStyle(
                            color: _labelSoft,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          formatUsd(cart),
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
                          rates.toBs(cart) != null
                              ? formatBs(rates.toBs(cart)!)
                              : '— Bs',
                          style: const TextStyle(
                            color: _bsSoft,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (showTotal) ...[
                          const SizedBox(height: 10),
                          Text(
                            title,
                            style: const TextStyle(
                              color: _labelSoft,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            formatUsd(total),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: rates.loading ? null : () => rates.refresh(),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
                        decoration: BoxDecoration(
                          color: _pillBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                rate != null
                                    ? 'Tasa BCV: ${formatBs(rate)}'
                                    : 'Tasa BCV: —',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 4),
                            if (rates.loading)
                              const SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.5,
                                  color: Colors.white,
                                ),
                              )
                            else
                              const Icon(
                                Icons.refresh,
                                size: 14,
                                color: Colors.white,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
