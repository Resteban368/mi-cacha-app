import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/features/business_account/domain/entities/business_account.dart';
import 'package:mi_cancha/features/business_account/presentation/widgets/subscription_card.dart';

void main() {
  Future<void> pumpCard(WidgetTester tester, int salesModulePrice) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SubscriptionCard(
              subscription: Subscription(
                planName: 'Mi Cancha',
                monthlyPrice: 117000,
                salesModulePrice: salesModulePrice,
                since: DateTime(2026),
                nextPayment: DateTime(2026, 2),
                courtLimit: 3,
                courtsInUse: 1,
                benefits: const [],
              ),
              onUpgrade: () {},
              onRequestMoreCourts: () {},
              onBillingHistory: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('con el módulo suma el total y lo desglosa', (tester) async {
    await pumpCard(tester, 50000);

    expect(find.text('Total a pagar'), findsOneWidget);
    expect(find.textContaining(r'$167.000'), findsOneWidget);
    expect(find.text('Plan Mi Cancha'), findsOneWidget);
    expect(find.text('Ventas e inventario'), findsOneWidget);
    expect(find.textContaining(r'$50.000'), findsOneWidget);
    expect(find.text('Sin sobrecostos'), findsNothing);
  });

  testWidgets('sin el módulo el total es el del plan', (tester) async {
    await pumpCard(tester, 0);

    expect(find.textContaining(r'$117.000'), findsOneWidget);
    expect(find.text('Ventas e inventario'), findsNothing);
    expect(find.text('Sin sobrecostos'), findsOneWidget);
  });
}
