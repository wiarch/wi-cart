import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class SearchSelectOption<T> {
  const SearchSelectOption({
    required this.value,
    required this.label,
    this.searchText,
    this.leading,
    this.pinned = false,
  });

  final T value;
  final String label;

  /// Extra text included in the filter. Defaults to [label].
  final String? searchText;
  final Widget? leading;

  /// Stays visible while the query filters the rest. Use for "add new".
  final bool pinned;
}

/// Form select whose menu has a search box.
class SearchableSelect<T> extends StatefulWidget {
  const SearchableSelect({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final List<SearchSelectOption<T>> options;
  final T value;
  final ValueChanged<T>? onChanged;

  @override
  State<SearchableSelect<T>> createState() => _SearchableSelectState<T>();
}

class _SearchableSelectState<T> extends State<SearchableSelect<T>> {
  final _link = LayerLink();
  OverlayEntry? _entry;

  @override
  void didUpdateWidget(covariant SearchableSelect<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _entry?.markNeedsBuild();
  }

  @override
  void dispose() {
    _removeEntry();
    super.dispose();
  }

  void _removeEntry() {
    _entry?.remove();
    _entry = null;
  }

  void _close() {
    _removeEntry();
  }

  void _open() {
    if (widget.onChanged == null) return;
    _close();
    final box = context.findRenderObject() as RenderBox;
    final size = box.size;
    final origin = box.localToGlobal(Offset.zero);
    final media = MediaQuery.of(context);
    final spaceBelow =
        media.size.height - origin.dy - size.height - media.padding.bottom;
    final openUp = spaceBelow < 280 && origin.dy > spaceBelow;

    _entry = OverlayEntry(
      builder: (overlayContext) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: _close,
                behavior: HitTestBehavior.opaque,
              ),
            ),
            CompositedTransformFollower(
              link: _link,
              showWhenUnlinked: false,
              targetAnchor:
                  openUp ? Alignment.topLeft : Alignment.bottomLeft,
              followerAnchor:
                  openUp ? Alignment.bottomLeft : Alignment.topLeft,
              offset: Offset(0, openUp ? -4 : 4),
              child: Material(
                elevation: 8,
                color: AppTheme.mint,
                shadowColor: AppTheme.ink800.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: size.width,
                    minWidth: size.width,
                    maxHeight: 320,
                  ),
                  child: _SelectMenu<T>(
                    options: widget.options,
                    selected: widget.value,
                    onPick: (value) {
                      _close();
                      widget.onChanged?.call(value);
                    },
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
    Overlay.of(context, rootOverlay: true).insert(_entry!);
  }

  @override
  Widget build(BuildContext context) {
    String? selected;
    for (final option in widget.options) {
      if (option.value == widget.value) {
        selected = option.label;
        break;
      }
    }
    return CompositedTransformTarget(
      link: _link,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: widget.onChanged == null ? null : _open,
        child: InputDecorator(
          isEmpty: selected == null,
          decoration: InputDecoration(
            labelText: widget.label,
            suffixIcon: const Icon(Icons.arrow_drop_down),
          ),
          child: Text(
            selected ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppTheme.ink700),
          ),
        ),
      ),
    );
  }
}

class _SelectMenu<T> extends StatefulWidget {
  const _SelectMenu({
    required this.options,
    required this.selected,
    required this.onPick,
  });

  final List<SearchSelectOption<T>> options;
  final T selected;
  final ValueChanged<T> onPick;

  @override
  State<_SelectMenu<T>> createState() => _SelectMenuState<T>();
}

class _SelectMenuState<T> extends State<_SelectMenu<T>> {
  final _search = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _fold(_search.text);
    final pinned = widget.options.where((o) => o.pinned).toList();
    final rest = widget.options.where((o) => !o.pinned).where((o) {
      if (query.isEmpty) return true;
      final haystack = _fold('${o.label} ${o.searchText ?? ''}');
      return haystack.contains(query);
    }).toList();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
          child: TextField(
            controller: _search,
            focusNode: _focus,
            autofocus: true,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Buscar',
              isDense: true,
              filled: true,
              fillColor: AppTheme.field,
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpiar',
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _search.clear();
                        setState(() {});
                        _focus.requestFocus();
                      },
                    ),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 252),
          child: ListView(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            children: [
              if (rest.isEmpty && (query.isNotEmpty || pinned.isEmpty))
                const ListTile(
                  dense: true,
                  enabled: false,
                  title: Text('Sin resultados'),
                ),
              for (final option in rest) _tile(option),
              if (pinned.isNotEmpty && rest.isNotEmpty)
                const Divider(height: 1),
              for (final option in pinned) _tile(option),
            ],
          ),
        ),
      ],
    );
  }

  String _fold(String input) {
    return input
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('ñ', 'n');
  }

  Widget _tile(SearchSelectOption<T> option) {
    final selected = option.value == widget.selected;
    return ListTile(
      dense: true,
      selected: selected,
      selectedTileColor: AppTheme.sage.withValues(alpha: 0.35),
      leading: option.leading,
      title: Text(
        option.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: AppTheme.ink700),
      ),
      onTap: () => widget.onPick(option.value),
    );
  }
}
