import 'package:equatable/equatable.dart';

import '../../../../core/catalogs/domain/entities/catalog_presentation_unit.dart';

/// Estado de un conteo físico (fijo en la plataforma).
enum StockCountStatus {
  abierto('ABIERTO', 'Abierto'),
  aprobado('APROBADO', 'Aprobado'),
  cancelado('CANCELADO', 'Cancelado');

  const StockCountStatus(this.apiCode, this.label);

  final String apiCode;
  final String label;

  static StockCountStatus fromApi(String? code) =>
      values.firstWhere((s) => s.apiCode == code, orElse: () => abierto);
}

/// Un producto dentro de un conteo, con su stock teórico congelado al iniciar.
class StockCountItem extends Equatable {
  const StockCountItem({
    required this.productId,
    required this.productName,
    required this.expectedStock,
    this.code,
    this.unit = CatalogPresentationUnit.unidad,
    this.countedStock,
    this.unitCost,
    this.appliedDelta,
  });

  final String productId;
  final String productName;
  final String? code;
  final CatalogPresentationUnit unit;

  /// Stock del sistema cuando se inició el conteo.
  final double expectedStock;

  /// Lo contado; `null` = todavía sin contar.
  final double? countedStock;

  /// Costo promedio al iniciar, para valorar las diferencias.
  final int? unitCost;

  /// Lo que se aplicó al stock al aprobar (`null` si no se ajustó).
  final double? appliedDelta;

  bool get isCounted => countedStock != null;

  @override
  List<Object?> get props => [
    productId,
    productName,
    code,
    unit,
    expectedStock,
    countedStock,
    unitCost,
    appliedDelta,
  ];
}

/// Totales de un conteo.
class StockCountSummary extends Equatable {
  const StockCountSummary({
    this.products = 0,
    this.counted = 0,
    this.withDifference = 0,
    this.shortageValue = 0,
    this.surplusValue = 0,
  });

  final int products;
  final int counted;

  /// Contados cuya cantidad no coincide con la del sistema.
  final int withDifference;

  /// Valor (a costo) de lo que falta y de lo que sobra; ambos positivos.
  final int shortageValue;
  final int surplusValue;

  int get pending => products - counted;

  @override
  List<Object?> get props => [
    products,
    counted,
    withDifference,
    shortageValue,
    surplusValue,
  ];
}

/// Toma física de inventario.
class StockCount extends Equatable {
  const StockCount({
    required this.id,
    required this.status,
    required this.createdAt,
    this.name,
    this.note,
    this.createdByName,
    this.closedAt,
    this.closedByName,
    this.summary = const StockCountSummary(),
    this.items = const [],
  });

  final String id;
  final StockCountStatus status;
  final String? name;
  final String? note;
  final String? createdByName;
  final DateTime createdAt;
  final DateTime? closedAt;
  final String? closedByName;
  final StockCountSummary summary;

  /// Vacío en el listado; el detalle trae todos los productos.
  final List<StockCountItem> items;

  bool get isOpen => status == StockCountStatus.abierto;

  @override
  List<Object?> get props => [
    id,
    status,
    name,
    note,
    createdByName,
    createdAt,
    closedAt,
    closedByName,
    summary,
    items,
  ];
}

/// Lo contado de un producto al guardar; `null` lo deja sin contar.
typedef StockCountLine = ({String productId, double? countedStock});
