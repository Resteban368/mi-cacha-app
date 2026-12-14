import 'package:equatable/equatable.dart';

import 'payment.dart';
import 'payment_line.dart';

/// Datos para registrar un pago manualmente desde el negocio.
class NewPayment extends Equatable {
  const NewPayment({
    required this.customerName,
    required this.amount,
    required this.method,
    required this.concept,
    this.customerId,
    this.reservationId,
    this.courtName,
    this.reservationStart,
    this.reference,
    this.note,
    this.lines,
  });

  final String customerName;
  final int amount;
  final PaymentMethod method;
  final PaymentConcept concept;
  final String? customerId;
  final String? reservationId;
  final String? courtName;
  final DateTime? reservationStart;
  final String? reference;
  final String? note;

  /// Pago dividido entre varios métodos (suman [amount]); `null` si se paga
  /// con uno solo ([method]).
  final List<PaymentLine>? lines;

  /// Si el medio de pago pide referencia bancaria / comprobante (opcional).
  static bool requiresReference(PaymentMethod method) =>
      method.requiresReference;

  @override
  List<Object?> get props => [
    customerName,
    amount,
    method,
    concept,
    customerId,
    reservationId,
    courtName,
    reservationStart,
    reference,
    note,
    lines,
  ];
}
