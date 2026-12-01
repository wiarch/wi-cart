import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wicart_mobile/ui/widgets/searchable_select.dart';

void main() {
  testWidgets('select menu filters and keeps pinned actions', (tester) async {
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SearchableSelect<String?>(
            label: 'Categoría',
            value: null,
            onChanged: (v) => picked = v,
            options: const [
              SearchSelectOption(value: null, label: 'Sin categoría'),
              SearchSelectOption(value: 'food', label: 'Comestibles'),
              SearchSelectOption(value: 'dairy', label: 'Lácteos'),
              SearchSelectOption(
                value: 'new',
                label: 'Agregar nueva categoría',
                pinned: true,
              ),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.byType(SearchableSelect<String?>));
    await tester.pumpAndSettle();

    expect(find.text('Buscar'), findsOneWidget);
    expect(find.text('Comestibles'), findsOneWidget);
    expect(find.text('Lácteos'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'lac');
    await tester.pump();

    expect(find.text('Lácteos'), findsOneWidget);
    expect(find.text('Comestibles'), findsNothing);
    expect(find.text('Agregar nueva categoría'), findsOneWidget);
    expect(find.byTooltip('Limpiar'), findsOneWidget);

    await tester.tap(find.byTooltip('Limpiar'));
    await tester.pump();
    expect(find.text('Comestibles'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('Sin resultados'), findsOneWidget);
    expect(find.text('Agregar nueva categoría'), findsOneWidget);

    await tester.tap(find.text('Agregar nueva categoría'));
    await tester.pumpAndSettle();
    expect(picked, 'new');
    expect(find.text('Buscar'), findsNothing);
  });
}
