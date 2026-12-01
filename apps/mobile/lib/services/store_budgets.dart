import 'package:shared_preferences/shared_preferences.dart';

/// Local purchase budget (USD) keyed by store id.
class StoreBudgets {
  StoreBudgets._();

  static String keyFor(String storeId) => 'store_budget_usd_$storeId';

  static Future<double?> get(String storeId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble(keyFor(storeId));
  }

  static Future<Map<String, double>> getMany(Iterable<String> storeIds) async {
    final prefs = await SharedPreferences.getInstance();
    final out = <String, double>{};
    for (final id in storeIds) {
      final v = prefs.getDouble(keyFor(id));
      if (v != null && v > 0) out[id] = v;
    }
    return out;
  }

  static Future<void> set(String storeId, double? usd) async {
    final prefs = await SharedPreferences.getInstance();
    final key = keyFor(storeId);
    if (usd == null || usd <= 0) {
      await prefs.remove(key);
    } else {
      await prefs.setDouble(key, usd);
    }
  }

  static Future<void> setMany(Iterable<String> storeIds, double? usd) async {
    for (final id in storeIds) {
      await set(id, usd);
    }
  }

  static Future<void> clear(String storeId) => set(storeId, null);
}
