import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/features/business_sales/domain/entities/cash_session.dart';
import 'package:mi_cancha/features/business_sales/presentation/widgets/cash_widgets.dart';

CashSession _session(String id, int day) => CashSession(
  id: id,
  openingCash: 50000,
  openedAt: DateTime(2026, 12, day, 8),
  closedAt: DateTime(2026, 12, day, 18),
  closedByName: 'Luis',
  expectedCash: 180000,
  countedCash: 180000,
  difference: 0,
  collected: 230000,
);

void main() {
  Future<List<List<String>>> open(
    WidgetTester tester, {
    Future<String?> Function(List<String>)? onReport,
  }) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final calls = <List<String>>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showCashHistoryDialog(
              context,
              loadPage: (_) async => (
                items: [_session('a', 11), _session('b', 12)],
                hasMore: false,
              ),
              onReport: onReport == null
                  ? null
                  : (ids) {
                      calls.add(ids);
                      return onReport(ids);
                    },
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    return calls;
  }

  testWidgets('sin onReport no hay casillas ni botón de informe', (
    tester,
  ) async {
    await open(tester);
    expect(find.byKey(const Key('select-a')), findsNothing);
    expect(find.byKey(const Key('report-generate')), findsNothing);
  });

  testWidgets('un cierre marcado pide el informe detallado de ese cierre', (
    tester,
  ) async {
    final calls = await open(tester, onReport: (_) async => null);
    FilledButton button() =>
        tester.widget<FilledButton>(find.byKey(const Key('report-generate')));
    expect(button().onPressed, isNull);

    await tester.tap(find.byKey(const Key('select-a')));
    await tester.pump();
    expect(find.text('Informe del cierre'), findsOneWidget);
    expect(find.textContaining('todo lo que se procesó'), findsOneWidget);

    await tester.tap(find.byKey(const Key('report-generate')));
    await tester.pumpAndSettle();
    expect(calls, [
      ['a'],
    ]);
  });

  testWidgets('marcar todos pide el resumen de varios cierres', (tester) async {
    final calls = await open(tester, onReport: (_) async => null);
    await tester.tap(find.byKey(const Key('report-select-all')));
    await tester.pump();
    expect(find.text('Informe de 2 cierres'), findsOneWidget);

    await tester.tap(find.byKey(const Key('report-generate')));
    await tester.pumpAndSettle();
    expect(calls.single, unorderedEquals(['a', 'b']));
  });

  testWidgets('si falla el informe, muestra el mensaje', (tester) async {
    await open(tester, onReport: (_) async => 'Sin conexión.');
    await tester.tap(find.byKey(const Key('select-b')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('report-generate')));
    await tester.pumpAndSettle();
    expect(find.text('Sin conexión.'), findsOneWidget);
  });
}
