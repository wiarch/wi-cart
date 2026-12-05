import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app_scope.dart';
import '../lists/import_list_sheet.dart';
import '../theme/app_theme.dart';
import '../widgets/money_text.dart';
import 'backup_page.dart';

const _switchActive = Color(0xFF244B3C);
const _logoutRed = Color(0xFFD32F2F);
const _cardShadow = BoxShadow(
  color: Color(0x0A000000),
  blurRadius: 8,
  offset: Offset(0, 2),
);

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, this.onLogout});

  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    final rates = AppScope.of(context).rates;
    return Scaffold(
      backgroundColor: AppTheme.mint,
      appBar: AppBar(title: const Text('Configuración')),
      body: ListenableBuilder(
        listenable: rates,
        builder: (context, _) {
          final timeFmt = DateFormat('HH:mm');
          final metaParts = <String>[];
          if (rates.effectiveDate != null &&
              rates.effectiveDate!.trim().isNotEmpty) {
            metaParts.add('Vigencia: ${rates.effectiveDate}');
          }
          if (rates.fetchedAt != null) {
            metaParts.add(
              'Act. ${timeFmt.format(rates.fetchedAt!.toLocal())}',
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Text(
                'Moneda',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              _SettingsCard(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Tasa BCV',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const Spacer(),
                          if (rates.loading)
                            const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          else
                            IconButton(
                              tooltip: 'Actualizar',
                              icon: const Icon(Icons.refresh),
                              onPressed: () => rates.refresh(),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        rates.usdToBs != null
                            ? '1 USD = ${formatBs(rates.usdToBs!)}'
                            : 'USD: sin tasa (usa Actualizar)',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              fontWeight: FontWeight.w600,
                              fontSize: 22,
                              height: 1.2,
                            ),
                      ),
                      if (rates.showEur) ...[
                        const SizedBox(height: 6),
                        Text(
                          rates.eurToBs != null
                              ? '1 EUR = ${formatBs(rates.eurToBs!)}'
                              : 'EUR: pendiente',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                      if (metaParts.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          metaParts.join(' • '),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                      if (rates.error != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Error: ${rates.error}',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              _SettingsCard(
                child: Column(
                  children: [
                    _PrefSwitch(
                      title: 'Mostrar total general de la lista',
                      subtitle:
                          'Muestra el total acumulado además del total del carrito',
                      value: rates.showListGrandTotal,
                      onChanged: rates.setShowListGrandTotal,
                    ),
                    const _CardDivider(),
                    _PrefSwitch(
                      title: 'Mostrar presupuesto junto al carrito',
                      subtitle:
                          'Muestra el presupuesto en la tienda al lado del carrito',
                      value: rates.showStoreBudget,
                      onChanged: rates.setShowStoreBudget,
                    ),
                    const _CardDivider(),
                    _PrefSwitch(
                      title: 'Mostrar Bs en tickets',
                      subtitle:
                          'Muestra bolívares además de USD en tickets y PDF',
                      value: rates.showTicketBs,
                      onChanged: rates.setShowTicketBs,
                    ),
                    const _CardDivider(),
                    _PrefSwitch(
                      title: 'Incluir tasa Euro (BCV)',
                      subtitle:
                          'Muestra el equivalente en euros usando la tasa oficial',
                      value: rates.showEur,
                      onChanged: rates.setShowEur,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _SettingsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                      child: Text(
                        'DATOS Y RESPALDO',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          letterSpacing: 0.8,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    _NavRow(
                      icon: Icons.file_download_outlined,
                      title: 'Importar',
                      onTap: () => _openImportSheet(context),
                    ),
                    const _CardDivider(indent: 56),
                    _NavRow(
                      icon: Icons.cloud_upload_outlined,
                      title: 'Exportar y respaldar datos',
                      onTap: () => _openBackupSheet(context),
                    ),
                  ],
                ),
              ),
              if (onLogout != null) ...[
                const SizedBox(height: 28),
                _SettingsCard(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        final scope = AppScope.of(context);
                        final nav = Navigator.of(context);
                        final token = await scope.api.getToken();
                        if (token != null) {
                          await scope.api.logout();
                          await scope.repo.onUserSwitch(null);
                        } else {
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setBool('guest_mode', false);
                        }
                        nav.popUntil((r) => r.isFirst);
                        onLogout!();
                      },
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.logout, color: _logoutRed, size: 22),
                            SizedBox(width: 10),
                            Text(
                              'Cerrar sesión',
                              style: TextStyle(
                                color: _logoutRed,
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  void _openImportSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppTheme.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        Future<void> pick(String kind) async {
          Navigator.pop(ctx);
          if (kind == 'text') {
            if (!context.mounted) return;
            await showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              backgroundColor: AppTheme.card,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              builder: (_) => const ImportListSheet(),
            );
            return;
          }
          if (!context.mounted) return;
          await importBackupOfKind(context, kind);
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Importar',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  leading: const Icon(Icons.content_paste_outlined),
                  title: const Text('Texto (SoftList)'),
                  subtitle: const Text('Pegar lista copiada'),
                  onTap: () => pick('text'),
                ),
                ListTile(
                  leading: const Icon(Icons.table_chart_outlined),
                  title: const Text('Excel'),
                  subtitle: const Text('.xls / .xlsx'),
                  onTap: () => pick('xls'),
                ),
                ListTile(
                  leading: const Icon(Icons.data_object_outlined),
                  title: const Text('JSON'),
                  onTap: () => pick('json'),
                ),
                ListTile(
                  leading: const Icon(Icons.archive_outlined),
                  title: const Text('wi-cart'),
                  subtitle: const Text('Archivo .wicart'),
                  onTap: () => pick('wicart'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openBackupSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final h = MediaQuery.sizeOf(ctx).height;
        return SizedBox(
          height: h * 0.88,
          child: Column(
            children: [
              const SizedBox(height: 8),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Exportar y respaldar datos',
                        style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Cerrar',
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              const Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 28),
                  child: BackupSection(showHeading: false),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppTheme.card,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [_cardShadow],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: child,
      ),
    );
  }
}

class _CardDivider extends StatelessWidget {
  const _CardDivider({this.indent = 0});

  final double indent;

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: indent,
      color: const Color(0x0F000000),
    );
  }
}

class _PrefSwitch extends StatelessWidget {
  const _PrefSwitch({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return SwitchListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(color: muted, fontSize: 13, height: 1.25),
      ),
      value: value,
      activeThumbColor: Colors.white,
      activeTrackColor: _switchActive,
      onChanged: onChanged,
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            children: [
              Icon(icon, color: AppTheme.ink700),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
