import 'dart:typed_data';

import 'package:equatable/equatable.dart';

import 'product.dart';

/// Excel elegido por el usuario para cargar productos nuevos.
class InventoryImportFile extends Equatable {
  const InventoryImportFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;

  @override
  List<Object?> get props => [name, bytes];
}

/// Producto que se crearía con una fila del Excel.
class ImportItem extends Equatable {
  const ImportItem({
    required this.row,
    required this.code,
    required this.name,
    required this.unit,
    required this.price,
    this.category = ProductCategory.otro,
    this.cost,
    this.quantity,
    this.minStock,
  });

  /// Fila del Excel.
  final int row;
  final String code;
  final String name;
  final ProductCategory category;

  /// Abreviatura de la unidad (und, kg…).
  final String unit;
  final int price;
  final int? cost;

  /// `null` = sin control de stock.
  final double? quantity;
  final double? minStock;

  @override
  List<Object?> get props => [
    row,
    code,
    name,
    category,
    unit,
    price,
    cost,
    quantity,
    minStock,
  ];
}

/// Problema de una fila (o general, con `row == 0`).
class ImportIssue extends Equatable {
  const ImportIssue({required this.row, required this.message, this.column});

  final int row;
  final String? column;
  final String message;

  @override
  List<Object?> get props => [row, column, message];
}

/// Resultado de revisar el Excel sin guardar nada.
class InventoryImportPreview extends Equatable {
  const InventoryImportPreview({
    required this.totalRows,
    required this.items,
    required this.errors,
    required this.errorCount,
    required this.withStock,
    required this.totalCost,
  });

  final int totalRows;
  final List<ImportItem> items;

  /// Hasta 100; [errorCount] es el total real.
  final List<ImportIssue> errors;
  final int errorCount;
  final int withStock;
  final int totalCost;

  /// Sin errores: se puede confirmar la carga.
  bool get valid => errorCount == 0 && items.isNotEmpty;

  @override
  List<Object?> get props => [
    totalRows,
    items,
    errors,
    errorCount,
    withStock,
    totalCost,
  ];
}

/// Lo que quedó creado tras confirmar.
class InventoryImportResult extends Equatable {
  const InventoryImportResult({
    required this.created,
    required this.entries,
    required this.totalCost,
  });

  final int created;
  final int entries;
  final int totalCost;

  @override
  List<Object?> get props => [created, entries, totalCost];
}
