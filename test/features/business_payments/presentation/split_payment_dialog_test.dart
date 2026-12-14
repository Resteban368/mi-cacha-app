import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/features/business_payments/domain/entities/payment.dart';
import 'package:mi_cancha/features/business_payments/domain/entities/payment_line.dart';
import 'package:mi_cancha/features/business_payments/presentation/widgets/split_payment_dialog.dart';

void main() {
  List<PaymentLine>? result;

  Future<void> open(WidgetTester tester, {int total = 50000}) async {
    result = null;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async => result = await showSplitPaymentDialog(
                  context,
                  total: total,
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  FilledButton confirm(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byKey(const Key('split-confirm')));

  testWidgets('parte con todo el total en efectivo y ya se puede confirmar', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Completo'), findsOneWidget);
    expect(confirm(tester).onPressed, isNotNull);
  });

  testWidgets('al bajar el efectivo falta repartir y no deja confirmar', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(find.byType(TextField).first, '30000');
    await tester.pump();
    expect(find.textContaining('Falta'), findsOneWidget);
    expect(confirm(tester).onPressed, isNull);
  });

  testWidgets('agregar otro método toma lo que falta y completa el total', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(find.byType(TextField).first, '30000');
    await tester.pump();
    await tester.tap(find.byKey(const Key('split-add')));
    await tester.pumpAndSettle();

    expect(find.text('Completo'), findsOneWidget);
    await tester.tap(find.byKey(const Key('split-confirm')));
    await tester.pumpAndSettle();

    expect(result, hasLength(2));
    expect(result![0].method, PaymentMethod.efectivo);
    expect(result![0].amount, 30000);
    expect(result![1].method, PaymentMethod.breB);
    expect(result![1].amount, 20000);
    expect(PaymentLine.sum(result!), 50000);
  });

  testWidgets('si las partes se pasan del total avisa y no confirma', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(find.byType(TextField).first, '30000');
    await tester.pump();
    await tester.tap(find.byKey(const Key('split-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), '25000');
    await tester.pump();
    expect(find.textContaining('Se pasa'), findsOneWidget);
    expect(confirm(tester).onPressed, isNull);
  });
}
