import 'dart:typed_data';

import 'package:equatable/equatable.dart';

/// Formato del informe de pagos (`format` en la API).
enum PaymentsReportFormat {
  pdf('pdf', 'PDF', 'application/pdf'),
  xlsx(
    'xlsx',
    'Excel',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  );

  const PaymentsReportFormat(this.apiCode, this.label, this.mimeType);

  final String apiCode;
  final String label;
  final String mimeType;
}

/// Qué pagos entran al informe: un día o un rango, y filtros opcionales.
class PaymentsReportRequest extends Equatable {
  const PaymentsReportRequest({
    required this.from,
    required this.to,
    required this.format,
    this.methodCode,
    this.customer,
  });

  /// Primer y último día (inclusive); solo cuenta la fecha, no la hora.
  final DateTime from;
  final DateTime to;
  final PaymentsReportFormat format;

  /// Código del método de pago (p. ej. `NEQUI`); `null` = todos.
  final String? methodCode;

  /// Parte del nombre del cliente; `null` = todos.
  final String? customer;

  @override
  List<Object?> get props => [from, to, format, methodCode, customer];
}

/// Archivo del informe ya descargado.
class PaymentsReportFile extends Equatable {
  const PaymentsReportFile({
    required this.name,
    required this.bytes,
    required this.mimeType,
  });

  /// Ej. `pagos-mi-negocio-2026-12-13.pdf`.
  final String name;
  final Uint8List bytes;
  final String mimeType;

  @override
  List<Object?> get props => [name, bytes, mimeType];
}
