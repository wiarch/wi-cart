import 'package:flutter_test/flutter_test.dart';
import 'package:wicart_mobile/utils/calculator_math.dart';

void main() {
  test('Bs to USD and USD to Bs with BCV-style rate', () {
    const rate = 950.0;
    expect(
      FxConverter.convert(amount: 9500, rate: rate, fromBs: true),
      10,
    );
    expect(
      FxConverter.convert(amount: 10, rate: rate, fromBs: false),
      9500,
    );
  });

  test('Euro rate converts Bs to EUR', () {
    const rate = 1020.0; // Bs per 1 EUR
    expect(
      FxConverter.convert(amount: 2040, rate: rate, fromBs: true),
      2,
    );
  });

  test('invalid rate or amount returns null', () {
    expect(
      FxConverter.convert(amount: 10, rate: 0, fromBs: false),
      isNull,
    );
    expect(
      FxConverter.convert(amount: 10, rate: -1, fromBs: true),
      isNull,
    );
  });

  test('keypad helpers', () {
    expect(FxConverter.appendDigit('0', '5'), '5');
    expect(FxConverter.appendDigit('12', '3'), '123');
    expect(FxConverter.appendDecimal('10'), '10.');
    expect(FxConverter.appendDecimal('10.'), '10.');
    expect(FxConverter.backspace('12'), '1');
    expect(FxConverter.backspace('1'), '0');
  });
}
