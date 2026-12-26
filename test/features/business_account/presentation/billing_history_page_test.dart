import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/features/business_account/data/datasources/billing_history_api_data_source.dart';
import 'package:mi_cancha/features/business_account/domain/entities/billing_payment.dart';
import 'package:mi_cancha/features/business_account/domain/repositories/billing_history_repository.dart';
import 'package:mi_cancha/features/business_account/presentation/bloc/billing_history_cubit.dart';
import 'package:mi_cancha/features/business_account/presentation/pages/billing_history_page.dart';

class _Fake implements BillingHistoryRepository {
  _Fake(this.payments);

  final List<BillingPayment> payments;

  @override
  Future<List<BillingPayment>> getPayments() async => payments;

  @override
  Future<InvoiceFile> downloadInvoice(BillingPayment payment) async =>
      InvoiceFile(name: 'comprobante-${payment.code}.pdf', bytes: Uint8List(1));
}

void main() {
  final payment = BillingHistoryApiDataSource.fromJson({
    'id': 'p1',
    'number': 12,
    'paidAt': '2026-12-26T17:00:00.000Z',
    'planName': 'Pro',
    'courts': null,
    'months': 1,
    'periodStart': '2027-01-26T17:00:00.000Z',
    'periodEnd': '2027-02-26T17:00:00.000Z',
    'discountTotal': 10000,
    'amount': 80000,
  });

  Future<void> pump(
    WidgetTester tester,
    List<BillingPayment> payments, {
    List<InvoiceFile>? shared,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider(
          create: (_) => BillingHistoryCubit(_Fake(payments))..load(),
          child: BillingHistoryPage(share: (f) async => shared?.add(f)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('lista el pago y comparte su comprobante', (tester) async {
    final shared = <InvoiceFile>[];
    await pump(tester, [payment], shared: shared);

    expect(find.text('MC-000012'), findsOneWidget);
    expect(find.text('Pro · 1 mes'), findsOneWidget);

    await tester.tap(find.text('Comprobante PDF'));
    await tester.pumpAndSettle();

    expect(shared.single.name, 'comprobante-MC-000012.pdf');
  });

  testWidgets('avisa cuando no hay pagos', (tester) async {
    await pump(tester, []);

    expect(find.text('Aún no tienes pagos registrados'), findsOneWidget);
  });
}
