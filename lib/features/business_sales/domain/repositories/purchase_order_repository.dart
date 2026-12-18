import '../entities/purchase_order.dart';

/// Lo que se manda al crear o editar una orden.
typedef PurchaseOrderDraft = ({
  String? supplierId,
  DateTime? expectedAt,
  String? note,
  List<PurchaseOrderLine> lines,
});

abstract interface class PurchaseOrderRepository {
  Future<({List<PurchaseOrder> items, int total})> list({
    PurchaseOrderStatus? status,
    String? search,
    required int page,
    required int pageSize,
  });

  /// Orden con sus líneas.
  Future<PurchaseOrder> detail(String id);

  Future<PurchaseOrder> create(PurchaseOrderDraft draft);

  /// Reemplaza las líneas; solo si todavía no ha recibido nada.
  Future<PurchaseOrder> update(String id, PurchaseOrderDraft draft);

  /// Recibe mercancía (total o parcial): entra al stock como entrada.
  Future<PurchaseOrder> receive(
    String id,
    List<ReceiveLine> lines, {
    String? note,
  });

  /// Cancela lo que falta; lo ya recibido queda en el stock.
  Future<PurchaseOrder> cancel(String id);

  /// Productos bajo su mínimo con cuánto pedir.
  Future<List<PurchaseSuggestion>> suggestions();
}
