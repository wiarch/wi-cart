import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app_scope.dart';
import '../../services/backup_service.dart';
import '../widgets/confirm_dialog.dart';

Future<void> shareListDialog(BuildContext context, String listId) {
  return _shareEntry(
    context,
    title: 'Compartir lista',
    done: (email) => 'Lista compartida con $email',
    sendEmail: (email) =>
        AppScope.of(context).api.shareList(listId: listId, email: email),
    buildDoc: () => BackupService(AppScope.of(context).repo).build(
      listIds: {listId},
    ),
    fileStem: 'lista',
  );
}

Future<void> shareStoreDialog(BuildContext context, String storeId) {
  return _shareEntry(
    context,
    title: 'Compartir tienda',
    done: (email) => 'Tienda compartida con $email',
    sendEmail: (email) =>
        AppScope.of(context).api.shareStore(storeId: storeId, email: email),
    buildDoc: () => BackupService(AppScope.of(context).repo).build(
      storeId: storeId,
    ),
    fileStem: 'tienda',
  );
}

Future<void> _shareEntry(
  BuildContext context, {
  required String title,
  required String Function(String email) done,
  required Future<void> Function(String email) sendEmail,
  required Future<Map<String, dynamic>> Function() buildDoc,
  required String fileStem,
}) async {
  final api = AppScope.of(context).api;
  final token = await api.getToken();
  if (!context.mounted) return;

  if (token == null) {
    await _guestShareSheet(
      context,
      title: title,
      buildDoc: buildDoc,
      fileStem: fileStem,
    );
    return;
  }

  await _emailShareDialog(
    context,
    title: title,
    done: done,
    sendEmail: sendEmail,
  );
}

Future<void> _emailShareDialog(
  BuildContext context, {
  required String title,
  required String Function(String email) done,
  required Future<void> Function(String email) sendEmail,
}) async {
  final me = await AppScope.of(context).api.getUser();
  if (!context.mounted) return;
  final mine = me?['email']?.toString();
  final ctrl = TextEditingController();
  final email = await showDialog<String>(
    context: context,
    builder: (ctx) => AppAlertDialog(
      title: title,
      confirmLabel: 'Compartir',
      onCancel: () => Navigator.pop(ctx),
      onConfirm: () => Navigator.pop(ctx, ctrl.text),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: 'Correo del destinatario',
              hintText: 'alguien@correo.com',
              helperText: mine == null ? null : 'Tu correo: $mine',
            ),
            textInputAction: TextInputAction.done,
            onSubmitted: (v) => Navigator.pop(ctx, v),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.pop(ctx, '__import__'),
            child: const Text('Importar archivo .wicart'),
          ),
        ],
      ),
    ),
  );
  if (email == '__import__') {
    if (!context.mounted) return;
    await importSharedWicartFile(context);
    return;
  }
  if (email == null || email.trim().isEmpty || !context.mounted) return;

  final target = email.trim();
  try {
    await sendEmail(target);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(done(target))),
    );
  } on DioException catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_shareError(e))),
    );
  }
}

Future<void> _guestShareSheet(
  BuildContext context, {
  required String title,
  required Future<Map<String, dynamic>> Function() buildDoc,
  required String fileStem,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                'Como invitado no hay nube. Comparte un archivo .wicart; '
                'en el otro dispositivo ábrelo con «Importar archivo recibido».',
                style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await _exportShareFile(
                    context,
                    buildDoc: buildDoc,
                    fileStem: fileStem,
                  );
                },
                icon: const Icon(Icons.ios_share_outlined),
                label: const Text('Compartir archivo'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await importSharedWicartFile(context);
                },
                icon: const Icon(Icons.file_open_outlined),
                label: const Text('Importar archivo recibido'),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> _exportShareFile(
  BuildContext context, {
  required Future<Map<String, dynamic>> Function() buildDoc,
  required String fileStem,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final raw = await buildDoc();
    final doc = remapBackupIds(raw);
    final bytes = await compute(encodeBackupJson, doc);
    final root = await getApplicationDocumentsDirectory();
    final dir = Directory('${root.path}/shares');
    await dir.create(recursive: true);
    final stamp = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final name =
        'wi-cart-$fileStem-${stamp.year}${two(stamp.month)}${two(stamp.day)}-'
        '${two(stamp.hour)}${two(stamp.minute)}.wicart';
    final file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(file.path, mimeType: 'application/json', name: name),
        ],
        subject: name,
        fileNameOverrides: [name],
      ),
    );
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text('No se pudo compartir: $e')),
    );
  }
}

/// Picks a .wicart / backup JSON and restores it into the local DB.
Future<void> importSharedWicartFile(BuildContext context) async {
  final scope = AppScope.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final file = await openFile(
    acceptedTypeGroups: [
      const XTypeGroup(
        label: 'wi-cart',
        extensions: ['wicart', 'json'],
      ),
    ],
  );
  if (file == null) return;
  try {
    final bytes = await file.readAsBytes();
    final doc = await compute(decodeBackupJson, bytes);
    if (doc['format'] != backupFormat) {
      throw const FormatException('Archivo no es un respaldo wi-cart');
    }
    final n = await BackupService(scope.repo).restore(doc);
    try {
      await scope.sync.syncNow();
    } catch (_) {}
    messenger.showSnackBar(
      SnackBar(content: Text('Importado ($n registros)')),
    );
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text('No se pudo importar: $e')),
    );
  }
}

String _shareError(DioException e) {
  final data = e.response?.data;
  if (data is Map) {
    final errors = data['errors'];
    if (errors is Map) {
      for (final key in ['email', 'username']) {
        final list = errors[key];
        if (list is List && list.isNotEmpty) return list.first.toString();
      }
    }
    final message = data['message'];
    if (message is String && message.isNotEmpty) return message;
  }
  if (e.response?.statusCode == 404) return 'No encontrado';
  return 'No se pudo compartir. Revisa la conexión.';
}
