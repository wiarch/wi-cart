import 'dart:async';

/// Emits [combine] of latest values once both streams have emitted.
///
/// Returns a **broadcast** stream so Flutter rebuilds / multiple listeners
/// do not hit "Bad state: Stream has already been listened to".
Stream<R> combineLatest2<A, B, R>(
  Stream<A> a,
  Stream<B> b,
  R Function(A, B) combine,
) {
  late StreamController<R> controller;
  StreamSubscription<dynamic>? subA;
  StreamSubscription<dynamic>? subB;
  A? va;
  B? vb;
  var ha = false, hb = false;

  void emit() {
    if (ha && hb && !controller.isClosed) {
      controller.add(combine(va as A, vb as B));
    }
  }

  controller = StreamController<R>.broadcast(
    onListen: () {
      if (subA != null) return;
      subA = a.listen((v) {
        va = v;
        ha = true;
        emit();
      }, onError: controller.addError);
      subB = b.listen((v) {
        vb = v;
        hb = true;
        emit();
      }, onError: controller.addError);
    },
    onCancel: () async {
      if (controller.hasListener) return;
      await subA?.cancel();
      await subB?.cancel();
      subA = null;
      subB = null;
    },
  );

  return controller.stream;
}

/// Emits [combine] of latest values once all three streams have emitted.
Stream<R> combineLatest3<A, B, C, R>(
  Stream<A> a,
  Stream<B> b,
  Stream<C> c,
  R Function(A, B, C) combine,
) {
  final ab = combineLatest2(a, b, (A x, B y) => (x, y));
  return combineLatest2(ab, c, (r, C z) => combine(r.$1, r.$2, z));
}

/// Emits [combine] of latest values once all four streams have emitted.
Stream<R> combineLatest4<A, B, C, D, R>(
  Stream<A> a,
  Stream<B> b,
  Stream<C> c,
  Stream<D> d,
  R Function(A, B, C, D) combine,
) {
  final abc = combineLatest2(
    combineLatest2(a, b, (A x, B y) => (x, y)),
    c,
    (r, C z) => (r.$1, r.$2, z),
  );
  return combineLatest2(abc, d, (r, D w) => combine(r.$1, r.$2, r.$3, w));
}
