class ImportedLine {
  ImportedLine({
    required this.name,
    this.category,
    this.qty = 1,
    this.unitAbbr,
    this.price,
    this.note,
  });

  final String name;
  final String? category;
  final double qty;
  final String? unitAbbr;
  final double? price;
  String? note;
}

class ParsedListImport {
  const ParsedListImport({this.title, required this.lines});

  /// SoftList list name (first plain line before categories/products).
  final String? title;
  final List<ImportedLine> lines;
}

// "Nombre (1.05 kg) - $ 1.50": nombre, cantidad, unidad y precio opcional.
final _itemRe = RegExp(
  r'^(.+?)\s*\(\s*([\d.,]+)\s*([^\s()]+)\s*\)\s*(?:-\s*\$\s*([\d.,]+))?$',
);
// "Nombre - $ 2.60" sin cantidad: cantidad 1.
final _priceOnlyRe = RegExp(r'^(.+?)\s*-\s*\$\s*([\d.,]+)$');
final _noteRe = RegExp(r'^nota\s*:\s*(.*)$', caseSensitive: false);
final _letterRe = RegExp(r'[A-ZÁÉÍÓÚÑ]');
final _bulletRe = RegExp(r'^[\s\-–—•*·]+');
final _footerRe = RegExp(
  r'lista generada por|softlist|generada por la aplicaci',
  caseSensitive: false,
);

/// Strip SoftList / markdown bullets and leading spaces.
String stripImportBullet(String raw) =>
    raw.replaceFirst(_bulletRe, '').trim();

bool _isCategoryHeader(String line) =>
    !line.contains(r'$') &&
    line == line.toUpperCase() &&
    _letterRe.hasMatch(line);

/// Parsea texto pegado. Primera línea suelta = título de lista (no producto).
/// Encabezado = línea en mayúsculas sin precio ni cantidad.
/// Línea "Nota:" se asocia al producto anterior. Línea sin formato = producto qty 1.
ParsedListImport parseListImport(String text) {
  final out = <ImportedLine>[];
  String? title;
  String? category;
  for (final raw in text.split('\n')) {
    var line = raw.trim();
    if (line.isEmpty) continue;
    if (_footerRe.hasMatch(line)) continue;

    // SoftList lines often start with "- " before the product name.
    line = stripImportBullet(line);
    if (line.isEmpty) continue;

    final note = _noteRe.firstMatch(line);
    if (note != null) {
      final value = note.group(1)!.trim();
      if (out.isNotEmpty && value.isNotEmpty) {
        final last = out.last;
        last.note = last.note == null ? value : '${last.note}; $value';
      }
      continue;
    }

    final item = _itemRe.firstMatch(line);
    if (item != null) {
      out.add(ImportedLine(
        name: stripImportBullet(item.group(1)!),
        category: category,
        qty: _num(item.group(2)!) ?? 1,
        unitAbbr: item.group(3)!.toLowerCase(),
        price: item.group(4) == null ? null : _num(item.group(4)!),
      ));
      continue;
    }

    final priced = _priceOnlyRe.firstMatch(line);
    if (priced != null) {
      out.add(ImportedLine(
        name: stripImportBullet(priced.group(1)!),
        category: category,
        price: _num(priced.group(2)!),
      ));
      continue;
    }

    if (_isCategoryHeader(line)) {
      category = line;
      continue;
    }

    // First free-form line before any category/product = SoftList title.
    if (title == null && category == null && out.isEmpty) {
      title = line;
      continue;
    }

    out.add(ImportedLine(name: line, category: category));
  }
  return ParsedListImport(title: title, lines: out);
}

/// Convenience: products only (tests / callers that ignore title).
List<ImportedLine> parseListText(String text) => parseListImport(text).lines;

double? _num(String s) => double.tryParse(s.replaceAll(',', '.'));
