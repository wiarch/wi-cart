import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../theme/app_theme.dart';
import 'money_text.dart';

/// Summary card for the stores overview. Cart on the left; list total optional.
/// Purchase budgets are per-store (see [StoreListsPage]), not global here.
class TotalBanner extends StatelessWidget {
  const TotalBanner({
    super.key,
    required this.title,
    required this.total,
    required this.cart,
  });

  /// Label for the optional list-total block.
  final String title;
  final double total;
  final double cart;

  @override
  Widget build(BuildContext context) {
    final rates = AppScope.of(context).rates;
    return ListenableBuilder(
      listenable: rates,
      builder: (context, _) => _body(context, rates.showListGrandTotal),
    );
  }

  Widget _body(BuildContext context, bool showTotal) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.all(18),
      decoration: AppTheme.cardDecoration(),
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
            cart,
            style: theme.textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.w900,
              color: AppTheme.ink700,
              letterSpacing: -1,
            ),
          ),
          if (showTotal) ...[
            const SizedBox(height: 12),
            Text(
              title,
              style: theme.textTheme.labelMedium?.copyWith(color: muted),
            ),
            MoneyText(
              total,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }
}
