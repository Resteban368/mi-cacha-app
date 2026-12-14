import 'package:flutter_test/flutter_test.dart';
import 'package:mi_cancha/features/business_payments/domain/entities/payment.dart';
import 'package:mi_cancha/features/business_payments/domain/entities/payment_line.dart';

void main() {
  const cash = PaymentLine(method: PaymentMethod.efectivo, amount: 30000);
  const nequi = PaymentLine(method: PaymentMethod.nequi, amount: 20000);

  test('suma y lo que falta', () {
    expect(PaymentLine.sum([cash, nequi]), 50000);
    expect(PaymentLine.remaining(60000, [cash, nequi]), 10000);
    expect(PaymentLine.remaining(40000, [cash, nequi]), -10000);
  });

  test('solo es válido cuando suma exacto el total', () {
    expect(PaymentLine.validate(50000, [cash, nequi]), isNull);
    expect(PaymentLine.validate(60000, [cash, nequi]), contains('Falta'));
    expect(PaymentLine.validate(40000, [cash, nequi]), contains('superan'));
  });

  test('rechaza partes vacías, repetidas o sin partes', () {
    expect(PaymentLine.validate(1, const []), isNotNull);
    expect(
      PaymentLine.validate(30000, [
        cash,
        const PaymentLine(method: PaymentMethod.nequi, amount: 0),
      ]),
      contains('mayor a cero'),
    );
    expect(PaymentLine.validate(60000, [cash, cash]), contains('una sola vez'));
  });

  test('el siguiente método es el primero que no se usó', () {
    expect(
      PaymentLine.nextMethod([PaymentMethod.efectivo]),
      PaymentMethod.breB,
    );
    expect(PaymentLine.nextMethod(PaymentMethod.selectable), isNull);
  });
}
