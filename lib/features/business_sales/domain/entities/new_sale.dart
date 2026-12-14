import 'package:equatable/equatable.dart';

import '../../../business_payments/domain/entities/payment_line.dart';

/// Venta por registrar: consumo de [reservationId] o, sin reserva, venta
/// suelta pagada con [paymentMethod].
class NewSale extends Equatable {
  const NewSale({
    required this.quantities,
    this.reservationId,
    this.paymentMethod,
    this.reference,
    this.lines,
    this.customerName,
    this.note,
  });

  /// Productos por línea y unidades máximas de cada uno (límites de la API).
  static const maxItems = 30;
  static const maxQuantity = 999;

  /// Cantidad por id de producto, en su unidad de presentación.
  final Map<String, double> quantities;
  final String? reservationId;

  /// `code` del catálogo de métodos de pago (solo en una venta suelta).
  final String? paymentMethod;
  final String? reference;

  /// Pago dividido entre varios métodos (suman el total de la venta); en
  /// lugar de [paymentMethod] cuando hay más de uno.
  final List<PaymentLine>? lines;
  final String? customerName;

  /// Nota para la venta (p. ej. "sin hielo"); hasta [maxNote] caracteres.
  final String? note;

  static const maxNote = 300;

  bool get isWalkIn => reservationId == null;

  /// Se cobra ya (con uno o varios métodos).
  bool get hasPayment => paymentMethod != null || (lines?.isNotEmpty ?? false);

  @override
  List<Object?> get props => [
    quantities,
    reservationId,
    paymentMethod,
    reference,
    lines,
    customerName,
    note,
  ];
}
