import 'dart:typed_data';

/// Un pago de la suscripción a Mi Cancha.
class BillingPayment {
  const BillingPayment({
    required this.id,
    required this.number,
    required this.paidAt,
    required this.planName,
    required this.months,
    required this.periodStart,
    required this.periodEnd,
    required this.discountTotal,
    required this.amount,
    this.courts,
  });

  final String id;

  /// Consecutivo del comprobante.
  final int number;
  final DateTime paidAt;
  final String planName;
  final int? courts;
  final int months;
  final DateTime periodStart;
  final DateTime periodEnd;

  /// Descuento de todo el pago, en COP.
  final int discountTotal;

  /// Lo que se pagó, en COP.
  final int amount;

  /// «MC-000012», igual que en el PDF.
  String get code => 'MC-${number.toString().padLeft(6, '0')}';
}

/// Comprobante descargado, listo para compartir.
class InvoiceFile {
  const InvoiceFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}
