import 'package:equatable/equatable.dart';

import '../../../../core/catalogs/domain/entities/catalog_presentation_unit.dart';

/// Estado de una orden de compra (fijo en la plataforma).
enum PurchaseOrderStatus {
  pendiente('PENDIENTE', 'Pendiente'),
  parcial('PARCIAL', 'Parcial'),
  recibida('RECIBIDA', 'Recibida'),
  cancelada('CANCELADA', 'Cancelada');

  const PurchaseOrderStatus(this.apiCode, this.label);

  final String apiCode;
  final String label;

  static PurchaseOrderStatus fromApi(String? code) =>
      values.firstWhere((s) => s.apiCode == code, orElse: () => pendiente);
}

/// Una línea de la orden: lo pedido y lo que ya llegó.
class PurchaseOrderItem extends Equatable {
  const PurchaseOrderItem({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitCost,
    this.code,
    this.unit = CatalogPresentationUnit.unidad,
    this.receivedQuantity = 0,
  });

  final String productId;
  final String productName;
  final String? code;
  final CatalogPresentationUnit unit;
  final double quantity;

  /// Costo pactado por unidad, en pesos.
  final int unitCost;
  final double receivedQuantity;

  double get pendingQuantity {
    final pending = ((quantity - receivedQuantity) * 1000).round() / 1000;
    return pending < 0 ? 0 : pending;
  }

  int get lineTotal => (quantity * unitCost).round();

  @override
  List<Object?> get props => [
    productId,
    productName,
    code,
    unit,
    quantity,
    unitCost,
    receivedQuantity,
  ];
}

class PurchaseOrderSummary extends Equatable {
  const PurchaseOrderSummary({
    this.lines = 0,
    this.orderedUnits = 0,
    this.receivedUnits = 0,
    this.total = 0,
    this.receivedValue = 0,
  });

  final int lines;
  final double orderedUnits;
  final double receivedUnits;

  /// Valor de lo pedido y de lo que ya llegó, a costo pactado.
  final int total;
  final int receivedValue;

  @override
  List<Object?> get props => [
    lines,
    orderedUnits,
    receivedUnits,
    total,
    receivedValue,
  ];
}

/// Orden de compra a un proveedor.
class PurchaseOrder extends Equatable {
  const PurchaseOrder({
    required this.id,
    required this.number,
    required this.status,
    required this.createdAt,
    this.supplierId,
    this.supplierName,
    this.note,
    this.expectedAt,
    this.createdByName,
    this.closedAt,
    this.summary = const PurchaseOrderSummary(),
    this.items = const [],
  });

  final String id;

  /// Consecutivo por negocio (Orden #N).
  final int number;
  final PurchaseOrderStatus status;
  final String? supplierId;
  final String? supplierName;
  final String? note;
  final DateTime? expectedAt;
  final String? createdByName;
  final DateTime createdAt;
  final DateTime? closedAt;
  final PurchaseOrderSummary summary;

  /// Vacío en el listado; el detalle trae las líneas.
  final List<PurchaseOrderItem> items;

  /// Todavía puede recibir mercancía o cancelarse.
  bool get isOpen =>
      status == PurchaseOrderStatus.pendiente ||
      status == PurchaseOrderStatus.parcial;

  /// Solo se edita mientras no ha llegado nada.
  bool get isEditable => status == PurchaseOrderStatus.pendiente;

  @override
  List<Object?> get props => [
    id,
    number,
    status,
    supplierId,
    supplierName,
    note,
    expectedAt,
    createdByName,
    createdAt,
    closedAt,
    summary,
    items,
  ];
}

/// Lo que se pide de un producto al crear o editar una orden.
typedef PurchaseOrderLine = ({String productId, double quantity, int unitCost});

/// Lo que llegó de un producto; [unitCost] solo si cambió el costo.
typedef ReceiveLine = ({String productId, double quantity, int? unitCost});

/// Producto en o bajo su mínimo, con cuánto pedir.
class PurchaseSuggestion extends Equatable {
  const PurchaseSuggestion({
    required this.productId,
    required this.productName,
    required this.stock,
    required this.minStock,
    required this.onOrder,
    required this.suggestedQuantity,
    this.code,
    this.unit = CatalogPresentationUnit.unidad,
    this.unitCost,
    this.supplierId,
    this.supplierName,
  });

  final String productId;
  final String productName;
  final String? code;
  final CatalogPresentationUnit unit;
  final double stock;
  final double minStock;

  /// Lo que ya está pedido en órdenes abiertas.
  final double onOrder;
  final double suggestedQuantity;
  final int? unitCost;

  /// Proveedor de la última entrada del producto.
  final String? supplierId;
  final String? supplierName;

  @override
  List<Object?> get props => [
    productId,
    productName,
    code,
    unit,
    stock,
    minStock,
    onOrder,
    suggestedQuantity,
    unitCost,
    supplierId,
    supplierName,
  ];
}
