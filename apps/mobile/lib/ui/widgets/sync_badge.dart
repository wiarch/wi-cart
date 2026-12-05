import 'dart:async';

import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../sync/sync_engine.dart';
import 'sync_queue_sheet.dart';

const _actionInk = Color(0xFF244B3C);
const _offlineColor = Color(0xFFE53935);

/// Sync action in AppBar — always visible (cloud / spinning sync).
/// Tap: sync now. Long press: queue details.
class SyncBadge extends StatefulWidget {
  const SyncBadge({super.key});

  @override
  State<SyncBadge> createState() => _SyncBadgeState();
}

class _SyncBadgeState extends State<SyncBadge> {
  StreamSubscription<SyncStatus>? _sub;
  SyncStatus _status = SyncStatus(online: true, pending: 0);
  var _wired = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_wired) return;
    _wired = true;
    final sync = AppScope.of(context).sync;
    _status = sync.lastStatus;
    _sub = sync.status$.listen(
      (s) {
        if (!mounted) return;
        setState(() => _status = s);
      },
      onError: (_) {},
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sync = AppScope.of(context).sync;
    final s = _status;
    final color = s.online ? _actionInk : _offlineColor;
    final icon = Icon(
      s.syncing ? Icons.sync : Icons.cloud_outlined,
      color: color,
    );
    return IconButton(
      tooltip: s.online
          ? (s.syncing ? 'Sincronizando…' : 'Sincronizar')
          : 'Sin conexión',
      onPressed: () => sync.syncNow(),
      onLongPress: () => showSyncQueueSheet(context),
      icon: s.pending > 0
          ? Badge(
              backgroundColor: const Color(0xFFE53935),
              label: Text('${s.pending}'),
              child: icon,
            )
          : icon,
    );
  }
}
