import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// BCV rates (Bs per 1 USD / 1 EUR). Fetched on app open via bcv.today.
class ExchangeRateService extends ChangeNotifier {
  ExchangeRateService({Dio? dio}) : _dio = dio ?? Dio();

  static const apiUrl = 'https://bcv.today/api/v1/rate.json';

  static const _kUsd = 'bcv_usd_rate'; // legacy: official USD (migrated)
  static const _kUsdOfficial = 'bcv_usd_official';
  static const _kUsdManual = 'bcv_usd_manual';
  static const _kEur = 'bcv_eur_rate';
  static const _kFetched = 'bcv_fetched_at';
  static const _kEffective = 'bcv_effective_date';
  static const _kShowEur = 'bcv_show_eur';
  static const _kShowListTotal = 'show_list_grand_total';
  static const _kShowStoreBudget = 'show_store_budget';
  static const _kShowTicketBs = 'show_ticket_bs';

  final Dio _dio;

  /// Active USD rate: manual override if set, otherwise official BCV.
  double? usdToBs;
  double? usdOfficial;
  double? usdManual;
  double? eurToBs;
  DateTime? fetchedAt;
  String? effectiveDate;
  bool showEur = false;

  /// When false, list and store summaries show only the cart total.
  bool showListGrandTotal = false;

  /// When false, the store lists screen hides the purchase budget.
  bool showStoreBudget = false;

  /// When false, tickets/PDF show USD only (no Bs conversion lines).
  bool showTicketBs = false;
  bool loading = false;
  String? error;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    usdOfficial =
        prefs.getDouble(_kUsdOfficial) ?? prefs.getDouble(_kUsd);
    usdManual = prefs.getDouble(_kUsdManual);
    _applyUsd();
    eurToBs = prefs.getDouble(_kEur);
    showEur = prefs.getBool(_kShowEur) ?? false;
    showListGrandTotal = prefs.getBool(_kShowListTotal) ?? false;
    showStoreBudget = prefs.getBool(_kShowStoreBudget) ?? false;
    showTicketBs = prefs.getBool(_kShowTicketBs) ?? false;
    effectiveDate = prefs.getString(_kEffective);
    final raw = prefs.getString(_kFetched);
    if (raw != null) fetchedAt = DateTime.tryParse(raw);
    notifyListeners();
  }

  void _applyUsd() => usdToBs = usdManual ?? usdOfficial;

  /// Manual Bs-per-USD override. Pass null to fall back to official BCV.
  Future<void> setManualUsdToBs(double? value) async {
    usdManual = (value == null || value <= 0) ? null : value;
    final prefs = await SharedPreferences.getInstance();
    if (usdManual == null) {
      await prefs.remove(_kUsdManual);
    } else {
      await prefs.setDouble(_kUsdManual, usdManual!);
    }
    _applyUsd();
    notifyListeners();
  }

  Future<void> setShowListGrandTotal(bool value) async {
    showListGrandTotal = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kShowListTotal, value);
    notifyListeners();
  }

  Future<void> setShowStoreBudget(bool value) async {
    showStoreBudget = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kShowStoreBudget, value);
    notifyListeners();
  }

  Future<void> setShowTicketBs(bool value) async {
    showTicketBs = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kShowTicketBs, value);
    notifyListeners();
  }

  Future<void> setShowEur(bool value) async {
    showEur = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kShowEur, value);
    notifyListeners();
    // Refresh so EUR is always up to date when enabled.
    if (value) await refresh();
  }

  /// Call on every cold start (and manually from settings).
  Future<void> refresh() async {
    loading = true;
    error = null;
    // Avoid notifyListeners during an active build (e.g. sheet open).
    _scheduleNotify();
    try {
      // No custom headers: Cache-Control triggers a CORS preflight that
      // bcv.today rejects (405). Simple GET already returns ACAO: *.
      final res = await _dio.get<Map<String, dynamic>>(
        apiUrl,
        options: Options(responseType: ResponseType.json),
      );
      final data = res.data ?? {};
      final usd = _asDouble(data['USD']);
      final eur = _asDouble(data['EUR']);
      if (usd == null || usd <= 0) {
        throw StateError('Respuesta BCV sin USD');
      }
      usdOfficial = usd;
      _applyUsd();
      if (eur != null && eur > 0) eurToBs = eur;
      effectiveDate = data['effective_date']?.toString() ??
          data['date']?.toString();
      fetchedAt = DateTime.now().toUtc();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_kUsdOfficial, usd);
      if (eurToBs != null) await prefs.setDouble(_kEur, eurToBs!);
      if (effectiveDate != null) {
        await prefs.setString(_kEffective, effectiveDate!);
      }
      await prefs.setString(_kFetched, fetchedAt!.toIso8601String());
    } catch (e) {
      error = e.toString();
      // Keep last cached rates if any.
    } finally {
      loading = false;
      _scheduleNotify();
    }
  }

  void _scheduleNotify() {
    final binding = WidgetsBinding.instance;
    if (binding.schedulerPhase == SchedulerPhase.idle ||
        binding.schedulerPhase == SchedulerPhase.postFrameCallbacks) {
      notifyListeners();
      return;
    }
    binding.addPostFrameCallback((_) => notifyListeners());
  }

  double? toBs(double usd) {
    if (usdToBs == null) return null;
    return usd * usdToBs!;
  }

  /// USD → EUR via Bs cross (only meaningful when both rates exist).
  double? toEur(double usd) {
    if (!showEur || usdToBs == null || eurToBs == null || eurToBs == 0) {
      return null;
    }
    return usd * usdToBs! / eurToBs!;
  }

  static double? _asDouble(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString().replaceAll(',', '.'));
  }
}
