import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../sync/sync_engine.dart';
import 'sync_queue_sheet.dart';

const _actionInk = Color(0xFF244B3C);
const _offlineColor = Color(0xFFE53935);

/// Sync action in AppBar. Tap: sync now. Long press: queue details.
class SyncBadge extends StatelessWidget {
  const SyncBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final sync = AppScope.of(context).sync;
    return StreamBuilder<SyncStatus>(
      stream: sync.status$,
      initialData: sync.lastStatus,
      builder: (context, snap) {
        final s = snap.data ?? sync.lastStatus;
        final color = s.online ? _actionInk : _offlineColor;
        return IconButton(
          tooltip: s.online
              ? (s.syncing ? 'Sincronizando…' : 'Sincronizar')
              : 'Sin conexión',
          onPressed: () => sync.syncNow(),
          onLongPress: () => showSyncQueueSheet(context),
          icon: Badge(
            isLabelVisible: s.pending > 0,
            backgroundColor: const Color(0xFFE53935),
            label: Text('${s.pending}'),
            child: Icon(
              s.syncing ? Icons.sync : Icons.cloud_sync_outlined,
              color: color,
            ),
          ),
        );
      },
    );
  }
}
