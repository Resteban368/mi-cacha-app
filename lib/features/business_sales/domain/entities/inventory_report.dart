import 'dart:typed_data';

import 'package:equatable/equatable.dart';

/// Informe de inventario descargable (fijo en la plataforma).
enum InventoryReportType {
  /// Cuánto hay: código, producto, unidad y cantidad.
  balance('balance', 'Saldo de inventario', 'Cuánto tienes de cada producto'),

  /// Cuánto cuesta lo que hay: suma costo unitario y valor total.
  valuation(
    'valuation',
    'Valoración de inventario',
    'Cuánto cuesta lo que tienes guardado',
  );

  const InventoryReportType(this.apiCode, this.label, this.description);

  /// Valor exacto que envía la API (`type`).
  final String apiCode;
  final String label;
  final String description;
}

/// Formato del archivo (`format` en la API).
enum InventoryReportFormat {
  pdf('pdf', 'PDF', 'application/pdf'),
  xlsx(
    'xlsx',
    'Excel',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  );

  const InventoryReportFormat(this.apiCode, this.label, this.mimeType);

  final String apiCode;
  final String label;
  final String mimeType;
}

/// Archivo del informe ya descargado.
class InventoryReportFile extends Equatable {
  const InventoryReportFile({
    required this.name,
    required this.bytes,
    required this.mimeType,
  });

  /// Ej. `saldo-inventario-mi-negocio-2026-12-13.pdf`.
  final String name;
  final Uint8List bytes;
  final String mimeType;

  @override
  List<Object?> get props => [name, bytes, mimeType];
}
