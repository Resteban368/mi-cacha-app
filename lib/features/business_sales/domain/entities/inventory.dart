import 'package:equatable/equatable.dart';

import 'product.dart';

/// Existencias de los productos activos y sus alertas.
class InventoryOverview extends Equatable {
  const InventoryOverview({
    this.items = const [],
    this.tracked = 0,
    this.low = 0,
    this.out = 0,
  });

  /// Productos activos (con y sin control de stock), por nombre.
  final List<Product> items;

  /// Con control de stock, con stock bajo (aún con unidades) y agotados.
  final int tracked;
  final int low;
  final int out;

  /// Productos que piden atención: agotados más los de stock bajo.
  int get alerts => low + out;

  @override
  List<Object?> get props => [items, tracked, low, out];
}

/// Por qué cambió el stock (fijo en la plataforma).
enum StockMovementType {
  entrada('ENTRADA', 'Entrada'),
  ajuste('AJUSTE', 'Ajuste'),
  venta('VENTA', 'Venta'),
  anulacion('ANULACION', 'Anulación');

  const StockMovementType(this.apiCode, this.label);

  final String apiCode;
  final String label;

  static StockMovementType fromApi(String? code) =>
      values.firstWhere((t) => t.apiCode == code, orElse: () => ajuste);
}

/// Motivo de un ajuste de stock (fijo en la plataforma).
enum StockAdjustmentReason {
  conteo('CONTEO', 'Conteo físico'),
  rotura('ROTURA', 'Rotura o daño'),
  vencido('VENCIDO', 'Vencido'),
  robo('ROBO', 'Robo o pérdida'),
  consumoInterno('CONSUMO_INTERNO', 'Consumo interno'),
  cortesia('CORTESIA', 'Cortesía'),
  otro('OTRO', 'Otro');

  const StockAdjustmentReason(this.apiCode, this.label);

  final String apiCode;
  final String label;

  /// `null` en los ajustes anteriores a que existieran los motivos.
  static StockAdjustmentReason? fromApi(String? code) {
    for (final reason in values) {
      if (reason.apiCode == code) return reason;
    }
    return null;
  }
}

/// Un cambio de stock de un producto.
class StockMovement extends Equatable {
  const StockMovement({
    required this.id,
    required this.productId,
    required this.productName,
    required this.type,
    required this.quantity,
    required this.stockAfter,
    required this.createdAt,
    this.reason,
    this.unitCost,
    this.supplierName,
    this.note,
    this.createdByName,
  });

  final String id;
  final String productId;
  final String productName;
  final StockMovementType type;

  /// Motivo del ajuste (solo en ajustes; `null` en los antiguos).
  final StockAdjustmentReason? reason;

  /// Cantidad que entra (+) o sale (−).
  final double quantity;
  final double stockAfter;
  final int? unitCost;
  final String? supplierName;
  final String? note;
  final String? createdByName;
  final DateTime createdAt;

  @override
  List<Object?> get props => [
    id,
    productId,
    productName,
    type,
    reason,
    quantity,
    stockAfter,
    unitCost,
    supplierName,
    note,
    createdByName,
    createdAt,
  ];
}

/// Valor de las existencias de un producto con control de stock.
class InventoryValuationItem extends Equatable {
  const InventoryValuationItem({
    required this.productId,
    required this.productName,
    required this.category,
    required this.stock,
    required this.costValue,
    required this.price,
    required this.saleValue,
    this.avgCost,
  });

  final String productId;
  final String productName;
  final ProductCategory category;
  final double stock;

  /// Costo promedio ponderado por unidad; `null` si nunca se registró una
  /// entrada con costo.
  final int? avgCost;

  /// stock × costo promedio (0 sin costo).
  final int costValue;
  final int price;

  /// stock × precio de venta.
  final int saleValue;

  @override
  List<Object?> get props => [
    productId,
    productName,
    category,
    stock,
    avgCost,
    costValue,
    price,
    saleValue,
  ];
}

/// Subtotal de una categoría en la valoración.
class InventoryValuationCategory extends Equatable {
  const InventoryValuationCategory({
    required this.category,
    required this.costValue,
    required this.saleValue,
    this.items = const [],
  });

  final ProductCategory category;
  final int costValue;
  final int saleValue;
  final List<InventoryValuationItem> items;

  @override
  List<Object?> get props => [category, costValue, saleValue, items];
}

/// Cuánto vale el inventario actual: a costo y a precio de venta.
class InventoryValuation extends Equatable {
  const InventoryValuation({
    this.categories = const [],
    this.totalCostValue = 0,
    this.totalSaleValue = 0,
  });

  final List<InventoryValuationCategory> categories;
  final int totalCostValue;
  final int totalSaleValue;

  /// Ganancia esperada si se vende todo a precio de lista.
  int get expectedMargin => totalSaleValue - totalCostValue;

  /// Productos sin costo registrado (su valor a costo cuenta como 0).
  int get withoutCost => categories.fold(
    0,
    (n, c) => n + c.items.where((i) => i.avgCost == null).length,
  );

  @override
  List<Object?> get props => [categories, totalCostValue, totalSaleValue];
}

/// Cómo cambiaron las existencias de un producto en un rango de fechas.
class InventoryVariationItem extends Equatable {
  const InventoryVariationItem({
    required this.productId,
    required this.productName,
    required this.category,
    required this.initialStock,
    required this.entries,
    required this.sales,
    required this.adjustments,
    required this.cancellations,
    required this.finalStock,
  });

  final String productId;
  final String productName;
  final ProductCategory category;

  /// Existencias justo antes del inicio del rango.
  final double initialStock;

  /// Cantidad comprada.
  final double entries;

  /// Cantidad vendida (positivo).
  final double sales;

  /// Ajustes por conteo físico (positivo o negativo).
  final double adjustments;

  /// Cantidad devuelta por ventas anuladas.
  final double cancellations;
  final double finalStock;

  /// Hubo algún movimiento en el rango.
  bool get moved =>
      entries != 0 || sales != 0 || adjustments != 0 || cancellations != 0;

  @override
  List<Object?> get props => [
    productId,
    productName,
    category,
    initialStock,
    entries,
    sales,
    adjustments,
    cancellations,
    finalStock,
  ];
}

/// Variación de existencias entre [from] y [to] (ambos incluidos).
class InventoryVariation extends Equatable {
  const InventoryVariation({
    required this.from,
    required this.to,
    this.items = const [],
  });

  final DateTime from;
  final DateTime to;
  final List<InventoryVariationItem> items;

  @override
  List<Object?> get props => [from, to, items];
}
