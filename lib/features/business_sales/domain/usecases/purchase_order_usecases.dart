import '../../../../core/usecase/usecase.dart';
import '../entities/purchase_order.dart';
import '../repositories/purchase_order_repository.dart';

typedef PurchaseOrdersParams = ({
  PurchaseOrderStatus? status,
  String? search,
  int page,
  int pageSize,
});

class GetPurchaseOrders
    implements
        UseCase<
          ({List<PurchaseOrder> items, int total}),
          PurchaseOrdersParams
        > {
  const GetPurchaseOrders(this._repository);

  final PurchaseOrderRepository _repository;

  @override
  Future<({List<PurchaseOrder> items, int total})> call(
    PurchaseOrdersParams params,
  ) => _repository.list(
    status: params.status,
    search: params.search,
    page: params.page,
    pageSize: params.pageSize,
  );
}

class GetPurchaseOrder implements UseCase<PurchaseOrder, String> {
  const GetPurchaseOrder(this._repository);

  final PurchaseOrderRepository _repository;

  @override
  Future<PurchaseOrder> call(String id) => _repository.detail(id);
}

class GetPurchaseSuggestions
    implements UseCase<List<PurchaseSuggestion>, NoParams> {
  const GetPurchaseSuggestions(this._repository);

  final PurchaseOrderRepository _repository;

  @override
  Future<List<PurchaseSuggestion>> call(NoParams _) =>
      _repository.suggestions();
}

/// Valida lo que comparten crear y editar una orden.
void validatePurchaseOrder(PurchaseOrderDraftCheck draft) {
  if (draft.lines.isEmpty) {
    throw ArgumentError('Agrega al menos un producto a la orden.');
  }
  final ids = {for (final l in draft.lines) l.productId};
  if (ids.length != draft.lines.length) {
    throw ArgumentError('Un producto está repetido en la orden.');
  }
  for (final line in draft.lines) {
    if (line.quantity <= 0) {
      throw ArgumentError('Escribe la cantidad de cada producto.');
    }
    if (line.quantity > SavePurchaseOrder.maxUnits) {
      throw ArgumentError('Máximo ${SavePurchaseOrder.maxUnits} por producto.');
    }
    if (line.unitCost < 0) {
      throw ArgumentError('El costo no puede ser negativo.');
    }
  }
  if ((draft.note?.length ?? 0) > SavePurchaseOrder.maxNote) {
    throw ArgumentError(
      'La nota admite hasta ${SavePurchaseOrder.maxNote} caracteres.',
    );
  }
}

typedef PurchaseOrderDraftCheck = ({
  List<PurchaseOrderLine> lines,
  String? note,
});

typedef SavePurchaseOrderParams = ({
  String? id,
  String? supplierId,
  DateTime? expectedAt,
  String? note,
  List<PurchaseOrderLine> lines,
});

/// Crea una orden o, con [SavePurchaseOrderParams.id], edita una pendiente.
class SavePurchaseOrder
    implements UseCase<PurchaseOrder, SavePurchaseOrderParams> {
  const SavePurchaseOrder(this._repository);

  final PurchaseOrderRepository _repository;

  static const maxUnits = 100000;
  static const maxNote = 300;

  @override
  Future<PurchaseOrder> call(SavePurchaseOrderParams params) {
    final note = params.note?.trim();
    validatePurchaseOrder((lines: params.lines, note: note));
    final draft = (
      supplierId: params.supplierId,
      expectedAt: params.expectedAt,
      note: note == null || note.isEmpty ? null : note,
      lines: params.lines,
    );
    final id = params.id;
    return id == null
        ? _repository.create(draft)
        : _repository.update(id, draft);
  }
}

typedef ReceivePurchaseOrderParams = ({
  String id,
  List<ReceiveLine> lines,
  String? note,
});

class ReceivePurchaseOrder
    implements UseCase<PurchaseOrder, ReceivePurchaseOrderParams> {
  const ReceivePurchaseOrder(this._repository);

  final PurchaseOrderRepository _repository;

  @override
  Future<PurchaseOrder> call(ReceivePurchaseOrderParams params) {
    final lines = [
      for (final line in params.lines)
        if (line.quantity > 0) line,
    ];
    if (lines.isEmpty) {
      throw ArgumentError('Escribe qué cantidad llegó.');
    }
    if (lines.any((l) => (l.unitCost ?? 0) < 0)) {
      throw ArgumentError('El costo no puede ser negativo.');
    }
    final note = params.note?.trim();
    return _repository.receive(
      params.id,
      lines,
      note: note == null || note.isEmpty ? null : note,
    );
  }
}

class CancelPurchaseOrder implements UseCase<PurchaseOrder, String> {
  const CancelPurchaseOrder(this._repository);

  final PurchaseOrderRepository _repository;

  @override
  Future<PurchaseOrder> call(String id) => _repository.cancel(id);
}
