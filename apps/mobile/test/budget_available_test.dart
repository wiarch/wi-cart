import 'package:flutter_test/flutter_test.dart';
import 'package:wicart_mobile/utils/spend_math.dart';

void main() {
  test('Disponible = presupuesto - movimientos - carrito (screenshot numbers)',
      () {
    // Bug was 500 - 60 - 28 - 88 = 324 (double-counting total 88).
    expect(
      budgetAvailable(budget: 500, extras: 60, inCart: 28),
      412,
    );
  });

  test('Disponible does not subtract total_gasto a second time', () {
    const extras = 60.0;
    const inCart = 28.0;
    const totalGasto = extras + inCart;
    final available = budgetAvailable(
      budget: 500,
      extras: extras,
      inCart: inCart,
    );
    expect(available, 500 - totalGasto);
    expect(available, isNot(500 - extras - inCart - totalGasto));
  });

  test('finalized spent still reduces Disponible once', () {
    expect(
      budgetAvailable(budget: 500, spent: 100, extras: 60, inCart: 28),
      312,
    );
  });
}
