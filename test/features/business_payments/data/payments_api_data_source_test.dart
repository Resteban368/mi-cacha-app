import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/features/business_payments/data/datasources/payments_api_data_source.dart';
import 'package:mi_cancha/features/business_payments/domain/entities/new_payment.dart';
import 'package:mi_cancha/features/business_payments/domain/entities/payment.dart';
import 'package:mi_cancha/features/business_payments/domain/entities/payment_line.dart';

import '../../../helpers/api_dio.dart';
import '../../../helpers/fake_http_adapter.dart';

Object? _body(Object? data) => data is String ? jsonDecode(data) : data;

void main() {
  Map<String, Object?> payment({
    String id = 'p1',
    String method = 'NEQUI',
    String status = 'PENDING',
    String receivedAt = '2026-10-14T15:00:00.000Z',
    int number = 7,
  }) => {
    'id': id,
    'number': number,
    'customerName': 'Camilo Méndez',
    'amount': 60000,
    'method': method,
    'concept': 'ANTICIPO',
    'receivedAt': receivedAt,
    'status': status,
    'reservationId': null,
    'courtName': 'Cancha 2',
    'reservationStart': '2026-10-14T23:00:00.000Z',
    'reference': 'M4829310',
    'note': null,
    'rejectionReason': null,
    'registeredByBusiness': false,
  };

  late FakeHttpAdapter adapter;
  late PaymentsApiDataSource source;

  setUp(() {
    adapter = FakeHttpAdapter((_) => (200, payment()));
    source = PaymentsApiDataSource(apiDio(adapter));
  });

  test('lista los pagos del más reciente al más antiguo', () async {
    adapter.handler = (options) => (
      200,
      options.path.endsWith('coupon-payments')
          ? <Object?>[]
          : [
              payment(id: 'viejo', receivedAt: '2026-10-13T10:00:00.000Z'),
              payment(id: 'nuevo', method: 'BRE_B', status: 'APPROVED'),
              payment(id: 'raro', method: 'CRIPTO', status: 'REJECTED'),
            ],
    );

    final list = await source.getPayments();

    expect(list.map((p) => p.id), ['nuevo', 'raro', 'viejo']);
    final nuevo = list.first;
    expect(nuevo.number, 7);
    expect(nuevo.method, PaymentMethod.breB);
    expect(nuevo.status, PaymentStatus.approved);
    expect(nuevo.concept, PaymentConcept.anticipo);
    expect(nuevo.reservationStart, DateTime.utc(2026, 10, 14, 23).toLocal());
    expect(list[1].method, PaymentMethod.otro);
    expect(list[1].status, PaymentStatus.rejected);
  });

  test('un pago con cupón se muestra como tal, parcial o completo', () async {
    Map<String, Object?> coupon(
      String id,
      num balanceAfter, {
      String? voidedAt,
    }) => {
      'id': id,
      'couponName': 'Fidelidad',
      'percent': 20,
      'courts': null,
      'customerName': 'Ana',
      'courtName': 'Cancha 2',
      'reservationStart': '2026-10-14T23:00:00.000Z',
      'amount': 20000,
      'balanceAfter': balanceAfter,
      'createdByName': 'Carlos',
      'createdAt': '2026-10-14T15:00:00.000Z',
      'voidedAt': voidedAt,
    };
    adapter.handler = (options) => (
      200,
      options.path.endsWith('coupon-payments')
          ? [
              coupon('c1', 80000),
              coupon('c2', 0, voidedAt: '2026-10-15T15:00:00.000Z'),
            ]
          : <Object?>[],
    );

    final list = await source.getPayments();

    expect(list.first.method, PaymentMethod.cupon);
    expect(list.first.isCoupon, isTrue);
    expect(list.first.status, PaymentStatus.approved);
    expect(list.first.couponDetail, 'Fidelidad · 20% · Pago parcial');
    expect(list.first.appliedBy, 'Carlos');
    expect(list[1].status, PaymentStatus.refunded);
    expect(list[1].couponDetail, 'Fidelidad · 20% · Pago completo');
    expect(PaymentMethod.selectable, isNot(contains(PaymentMethod.cupon)));
  });

  test('aprobar usa PATCH /:id/approve', () async {
    adapter.handler = (_) => (200, payment(status: 'APPROVED'));

    final updated = await source.updateStatus('p1', PaymentStatus.approved);

    final request = adapter.requests.single;
    expect(request.method, 'PATCH');
    expect(request.path, '/business/payments/p1/approve');
    expect(updated.status, PaymentStatus.approved);
  });

  test('rechazar envía el motivo', () async {
    adapter.handler = (_) => (200, payment(status: 'REJECTED'));

    await source.updateStatus(
      'p1',
      PaymentStatus.rejected,
      rejectionReason: 'No coincide el valor',
    );

    final request = adapter.requests.single;
    expect(request.path, '/business/payments/p1/reject');
    expect(_body(request.data), {'reason': 'No coincide el valor'});
  });

  test('volver a pendiente no se permite', () {
    expect(
      () => source.updateStatus('p1', PaymentStatus.pending),
      throwsArgumentError,
    );
  });

  test('crear envía códigos de la API y omite campos vacíos', () async {
    await source.create(
      const NewPayment(
        customerName: ' Camilo ',
        amount: 60000,
        method: PaymentMethod.bancolombiaQr,
        concept: PaymentConcept.saldo,
        reference: ' QR-77 ',
        note: '',
      ),
    );

    final request = adapter.requests.single;
    expect(request.method, 'POST');
    expect(request.path, '/business/payments');
    expect(_body(request.data), {
      'customerName': 'Camilo',
      'amount': 60000,
      'method': 'BANCOLOMBIA_QR',
      'concept': 'SALDO',
      'reference': 'QR-77',
    });
  });

  test('crear no envía customerId (la API lo rechaza con 400)', () async {
    await source.create(
      const NewPayment(
        customerName: 'Valderrama',
        customerId: 'cust-1',
        reservationId: 'res-1',
        amount: 70000,
        method: PaymentMethod.efectivo,
        concept: PaymentConcept.anticipo,
      ),
    );

    final body = _body(adapter.requests.single.data) as Map<String, dynamic>;
    expect(body.containsKey('customerId'), isFalse);
    expect(body['reservationId'], 'res-1');
  });

  test('pago dividido: un solo envío con una parte por método', () async {
    adapter.handler = (_) => (
      200,
      [
        {...payment(id: 'a', method: 'EFECTIVO'), 'amount': 30000},
        {...payment(id: 'b', method: 'NEQUI'), 'amount': 20000},
      ],
    );

    final created = await source.create(
      const NewPayment(
        customerName: 'Camilo Méndez',
        amount: 50000,
        method: PaymentMethod.efectivo,
        concept: PaymentConcept.total,
        reservationId: 'r1',
        lines: [
          PaymentLine(method: PaymentMethod.efectivo, amount: 30000),
          PaymentLine(
            method: PaymentMethod.nequi,
            amount: 20000,
            reference: ' N-1 ',
          ),
        ],
      ),
    );

    final request = adapter.requests.single;
    expect(request.path, endsWith('/business/payments/split'));
    expect(_body(request.data), {
      'customerName': 'Camilo Méndez',
      'concept': 'TOTAL',
      'lines': [
        {'method': 'EFECTIVO', 'amount': 30000},
        {'method': 'NEQUI', 'amount': 20000, 'reference': 'N-1'},
      ],
      'reservationId': 'r1',
    });
    expect(created.amount, 50000);
  });

  test('una sola parte se envía como un pago normal', () async {
    await source.create(
      const NewPayment(
        customerName: 'Camilo Méndez',
        amount: 50000,
        method: PaymentMethod.efectivo,
        concept: PaymentConcept.total,
        lines: [PaymentLine(method: PaymentMethod.efectivo, amount: 50000)],
      ),
    );
    expect(adapter.requests.single.path, isNot(endsWith('/split')));
  });

  test('"Otro medio" no se ofrece al registrar un pago', () {
    expect(PaymentMethod.selectable, isNot(contains(PaymentMethod.otro)));
    expect(PaymentMethod.selectable, contains(PaymentMethod.breB));
  });
}
