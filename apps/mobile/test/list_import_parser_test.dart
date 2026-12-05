import 'package:flutter_test/flutter_test.dart';
import 'package:wicart_mobile/services/list_import_parser.dart';
import 'package:wicart_mobile/ui/widgets/category_style.dart';

void main() {
  test('strips SoftList bullet dashes from product names', () {
    const raw = '''
DETERGENTES
- Ariel PWD 800g (1 un) - \$ 4.09
- Alive (2 kg) - \$ 2.45
''';
    final lines = parseListText(raw);
    expect(lines, hasLength(2));
    expect(lines[0].name, 'Ariel PWD 800g');
    expect(lines[0].name.startsWith('-'), isFalse);
    expect(lines[0].category, 'DETERGENTES');
    expect(lines[0].qty, 1);
    expect(lines[0].unitAbbr, 'un');
    expect(lines[0].price, closeTo(4.09, 0.001));
    expect(lines[1].name, 'Alive');
    expect(lines[1].qty, 2);
    expect(lines[1].unitAbbr, 'kg');
  });

  test('guesses clean icon for cleaning headers', () {
    expect(CategoryStyle.guessIcon('DETERGENTES'), 'clean');
    expect(CategoryStyle.guessIcon('LAVAPLATOS'), 'clean');
    expect(CategoryStyle.guessIcon('ARTÍCULOS DE LIMPIEZA (LISTA GENERAL)'),
        'clean');
    expect(CategoryStyle.guessIcon('PAPELES'), 'home');
  });
}
