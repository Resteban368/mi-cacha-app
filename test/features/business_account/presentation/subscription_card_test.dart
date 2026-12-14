import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/features/business_account/domain/entities/business_account.dart';
import 'package:mi_cancha/features/business_account/presentation/widgets/subscription_card.dart';

void main() {
  Future<void> pumpCard(
    WidgetTester tester,
    int salesModulePrice, {
    int discountAmount = 0,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SubscriptionCard(
              subscription: Subscription(
                planName: 'Mi Cancha',
                monthlyPrice: 117000,
                salesModulePrice: salesModulePrice,
                discountAmount: discountAmount,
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

  testWidgets('con descuento lo resta del total y lo desglosa', (tester) async {
    await pumpCard(tester, 50000, discountAmount: 16700);

    expect(find.textContaining(r'$150.300'), findsOneWidget);
    expect(find.text('Descuento'), findsOneWidget);
    expect(find.textContaining(r'− $16.700'), findsOneWidget);
    expect(find.text('Sin sobrecostos'), findsNothing);
  });

  testWidgets('descuento sin módulo: muestra plan y descuento', (tester) async {
    await pumpCard(tester, 0, discountAmount: 17000);

    expect(find.textContaining(r'$100.000'), findsWidgets);
    expect(find.text('Plan Mi Cancha'), findsOneWidget);
    expect(find.text('Descuento'), findsOneWidget);
    expect(find.text('Ventas e inventario'), findsNothing);
  });

  Future<void> pumpTrial(
    WidgetTester tester, {
    required int daysLeft,
    bool expired = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SubscriptionCard(
              subscription: Subscription(
                planName: 'Prueba',
                monthlyPrice: 0,
                since: DateTime(2026, 12, 9),
                nextPayment: DateTime(2026, 12, 24),
                courtLimit: 2,
                courtsInUse: 1,
                benefits: const [],
                nextPlanName: 'Mi Cancha',
                trialDaysLeft: daysLeft,
                trialExpired: expired,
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

  testWidgets('prueba: muestra 15 días y el día en que va', (tester) async {
    await pumpTrial(tester, daysLeft: 10);

    expect(find.textContaining('15 días'), findsWidgets);
    expect(find.text('Día 6 de 15 · quedan 10 días'), findsOneWidget);
    expect(find.textContaining('COP / mes'), findsNothing);
    expect(find.text('Cambiar al plan Mi Cancha'), findsOneWidget);
  });

  testWidgets('prueba vencida: avisa y ofrece WhatsApp', (tester) async {
    await pumpTrial(tester, daysLeft: 0, expired: true);

    expect(find.text('Vencida'), findsOneWidget);
    expect(find.textContaining('Prueba vencida'), findsOneWidget);
    expect(find.textContaining('320 880 6654'), findsOneWidget);
    expect(find.text('Contactar por WhatsApp'), findsOneWidget);
  });
}
