/// Rate source for the navbar currency converter.
enum FxRateSource { bcv, euro, custom }

/// Input currency side. [foreign] is USD for BCV/custom, EUR for euro.
enum FxInputSide { bs, foreign }

/// Pure Bs ↔ foreign conversion helpers (rate = Bs per 1 foreign unit).
class FxConverter {
  const FxConverter._();

  /// Bs → USD/EUR when [fromBs], else USD/EUR → Bs.
  static double? convert({
    required double amount,
    required double rate,
    required bool fromBs,
  }) {
    if (amount.isNaN || amount.isInfinite) return null;
    if (rate <= 0) return null;
    return fromBs ? amount / rate : amount * rate;
  }

  static String appendDigit(String raw, String digit) {
    if (raw == '0') return digit;
    if (raw.length >= 14) return raw;
    return raw + digit;
  }

  static String appendDecimal(String raw) {
    if (raw.contains('.')) return raw;
    if (raw.isEmpty) return '0.';
    return '$raw.';
  }

  static String backspace(String raw) {
    if (raw.length <= 1) return '0';
    return raw.substring(0, raw.length - 1);
  }
}
