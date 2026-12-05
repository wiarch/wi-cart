import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wicart_mobile/data/database.dart';
import 'package:wicart_mobile/data/outbox.dart';
import 'package:wicart_mobile/data/repository.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('defaults: units only; products and categories start empty', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final outbox = OutboxWriter(db);
    final repo = CartRepository(db, outbox);
    addTearDown(db.close);

    await repo.ensureDefaults();
    await repo.ensureDefaults();

    expect(await repo.getUnits(), hasLength(CartRepository.defaultUnits.length));
    expect(await repo.getCategories(), isEmpty);
    expect(await repo.getProducts(), isEmpty);
    expect(await outbox.pendingCount(), 0);
  });

  test('opening the app drops catalog rows already stuck in the queue', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final outbox = OutboxWriter(db);
    final repo = CartRepository(db, outbox);
    addTearDown(db.close);

    final now = DateTime.now().toUtc();
    await outbox.enqueue(
      entity: 'units',
      entityId: 'unit-1',
      op: SyncOp.update,
      clientUpdatedAt: now,
      payload: {'name': 'Kilogramo', 'abbreviation': 'kg'},
    );
    await outbox.enqueue(
      entity: 'categories',
      entityId: 'cat-1',
      op: SyncOp.update,
      clientUpdatedAt: now,
      payload: {
        'name': 'Lácteos',
        'icon': 'dairy',
        'color': '#1565C0',
      },
    );
    await outbox.enqueue(
      entity: 'products',
      entityId: 'prod-1',
      op: SyncOp.create,
      clientUpdatedAt: now,
      payload: {'name': 'Tomate'},
    );

    await repo.ensureDefaults();

    final pending = await outbox.pending();
    expect(pending.map((row) => row.entity), ['products']);
  });
}
