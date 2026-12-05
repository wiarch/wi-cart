import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../data/database.dart';
import '../../sync/sync_engine.dart';
import 'sync_queue_sheet.dart';

const _actionInk = Color(0xFF244B3C);
const _offlineColor = Color(0xFFE53935);

/// Cloud status icon (dark-green stroke). Red count badge while pending.
/// Tap: sync now. Long press: queue details.
class SyncBadge extends StatefulWidget {
  const SyncBadge({super.key});

  @override
  State<SyncBadge> createState() => _SyncBadgeState();
}

class _SyncBadgeState extends State<SyncBadge> {
  // Cached: a new stream per build restarts StreamBuilder (spinner/flicker).
  Stream<List<SyncOutboxData>>? _pending;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final sync = scope.sync;
    _pending ??= scope.db.select(scope.db.syncOutbox).watch();

    return StreamBuilder<SyncStatus>(
      stream: sync.status$,
      builder: (context, statusSnap) {
        final s = statusSnap.data;
        final online = s?.online ?? true;
        final syncing = s?.syncing ?? false;
        return StreamBuilder<List<SyncOutboxData>>(
          stream: _pending,
          builder: (context, pendingSnap) {
            final pending = pendingSnap.data?.length ?? s?.pending ?? 0;
            final icon = Icon(
              syncing ? Icons.sync : Icons.cloud_outlined,
              color: online ? _actionInk : _offlineColor,
            );
            return Tooltip(
              message: online
                  ? (syncing ? 'Sincronizando…' : 'Sincronizado')
                  : 'Sin conexión',
              child: IconButton(
                onPressed: () => sync.syncNow(),
                onLongPress: () => showSyncQueueSheet(context),
                icon: Badge(
                  isLabelVisible: pending > 0,
                  backgroundColor: const Color(0xFFE53935),
                  label: Text('$pending'),
                  child: icon,
                ),
              ),
            );
          },
        );
      },
    );
  }
}
