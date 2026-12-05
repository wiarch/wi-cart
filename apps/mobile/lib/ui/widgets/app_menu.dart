import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../settings/settings_page.dart';
import '../theme/app_theme.dart';

const _actionInk = Color(0xFF244B3C);

/// Opens Configuración. Use [gearIcon] for a flat settings glyph (Stores header).
class AppMenuButton extends StatefulWidget {
  const AppMenuButton({super.key, this.onLogout, this.gearIcon = false});

  final VoidCallback? onLogout;
  final bool gearIcon;

  @override
  State<AppMenuButton> createState() => _AppMenuButtonState();
}

class _AppMenuButtonState extends State<AppMenuButton> {
  String? _avatarUrl;
  String? _initial;

  @override
  void initState() {
    super.initState();
    if (!widget.gearIcon) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadUser());
    }
  }

  Future<void> _loadUser() async {
    if (!mounted) return;
    final api = AppScope.of(context).api;
    final user = await api.getUser();
    if (!mounted) return;
    final name = user?['name']?.toString() ?? user?['email']?.toString() ?? '';
    setState(() {
      _avatarUrl = user?['avatar_url']?.toString();
      _initial = name.isNotEmpty ? name.substring(0, 1).toUpperCase() : '?';
    });
  }

  void _open() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsPage(onLogout: widget.onLogout),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.gearIcon) {
      return IconButton(
        tooltip: 'Configuración',
        onPressed: _open,
        icon: const Icon(Icons.settings_outlined, color: _actionInk),
      );
    }
    return IconButton(
      tooltip: 'Configuración',
      onPressed: _open,
      icon: CircleAvatar(
        radius: 16,
        backgroundColor: AppTheme.sage,
        foregroundImage: _avatarUrl != null && _avatarUrl!.isNotEmpty
            ? NetworkImage(_avatarUrl!)
            : null,
        child: Text(
          _initial ?? '?',
          style: const TextStyle(
            color: AppTheme.ink800,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
