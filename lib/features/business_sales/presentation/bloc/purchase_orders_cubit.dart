import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/cash_session.dart';
import '../../domain/entities/inventory.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/purchase_order.dart';
import '../../domain/usecases/cash_usecases.dart';
import '../../domain/usecases/inventory_usecases.dart';
import '../../domain/usecases/purchase_order_usecases.dart';
import 'action_error.dart';

enum PurchaseLoad { loading, ready, failure }

final class PurchaseOrdersState extends Equatable {
  const PurchaseOrdersState({
    this.load = PurchaseLoad.loading,
    this.items = const [],
    this.total = 0,
    this.status,
    this.suggestions = 0,
  });

  final PurchaseLoad load;
  final List<PurchaseOrder> items;
  final int total;

  /// Filtro por estado; `null` = todas.
  final PurchaseOrderStatus? status;

  /// Productos bajo su mínimo que conviene pedir.
  final int suggestions;

  @override
  List<Object?> get props => [load, items, total, status, suggestions];
}

/// Órdenes de compra del negocio.
class PurchaseOrdersCubit extends Cubit<PurchaseOrdersState> {
  PurchaseOrdersCubit({
    required GetPurchaseOrders getOrders,
    required GetPurchaseSuggestions getSuggestions,
  }) : _get = getOrders,
       _suggestions = getSuggestions,
       super(const PurchaseOrdersState());

  final GetPurchaseOrders _get;
  final GetPurchaseSuggestions _suggestions;

  static const pageSize = 50;

  Future<void> load({PurchaseOrderStatus? Function()? status}) async {
    final filter = status == null ? state.status : status();
    try {
      final page = await _get((
        status: filter,
        search: null,
        page: 1,
        pageSize: pageSize,
      ));
      // Las sugerencias son un extra: si fallan, la lista igual se muestra.
      final suggestions = await _suggestions(
        const NoParams(),
      ).then((s) => s.length, onError: (_) => state.suggestions);
      if (isClosed) return;
      emit(
        PurchaseOrdersState(
          load: PurchaseLoad.ready,
          items: page.items,
          total: page.total,
          status: filter,
          suggestions: suggestions,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(
        PurchaseOrdersState(
          load: PurchaseLoad.failure,
          items: state.items,
          total: state.total,
          status: filter,
          suggestions: state.suggestions,
        ),
      );
    }
  }

  Future<void> setStatus(PurchaseOrderStatus? status) =>
      load(status: () => status);
}

final class PurchaseOrderState extends Equatable {
  const PurchaseOrderState({
    this.load = PurchaseLoad.loading,
    this.order,
    this.busy = false,
  });

  final PurchaseLoad load;
  final PurchaseOrder? order;
  final bool busy;

  PurchaseOrderState copyWith({
    PurchaseLoad? load,
    PurchaseOrder? order,
    bool? busy,
  }) => PurchaseOrderState(
    load: load ?? this.load,
    order: order ?? this.order,
    busy: busy ?? this.busy,
  );

  @override
  List<Object?> get props => [load, order, busy];
}

/// Una orden de compra: se consulta, se recibe y se cancela.
class PurchaseOrderCubit extends Cubit<PurchaseOrderState> {
  PurchaseOrderCubit({
    required GetPurchaseOrder getOrder,
    required ReceivePurchaseOrder receiveOrder,
    required CancelPurchaseOrder cancelOrder,
  }) : _get = getOrder,
       _receive = receiveOrder,
       _cancel = cancelOrder,
       super(const PurchaseOrderState());

  final GetPurchaseOrder _get;
  final ReceivePurchaseOrder _receive;
  final CancelPurchaseOrder _cancel;

  String? _id;

  Future<void> load(String id) async {
    _id = id;
    try {
      final order = await _get(id);
      if (isClosed) return;
      emit(state.copyWith(load: PurchaseLoad.ready, order: order));
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(load: PurchaseLoad.failure));
    }
  }

  /// Recibe mercancía. Devuelve el error para mostrar o `null`.
  Future<String?> receive(List<ReceiveLine> lines, {String? note}) async {
    final id = _id;
    if (id == null || state.busy) return null;
    emit(state.copyWith(busy: true));
    final error = await actionError(() async {
      final order = await _receive((id: id, lines: lines, note: note));
      if (!isClosed) emit(state.copyWith(order: order));
      return null;
    }, fallback: 'No se pudo registrar la recepción. Intenta de nuevo.');
    if (!isClosed) emit(state.copyWith(busy: false));
    return error;
  }

  Future<String?> cancel() async {
    final id = _id;
    if (id == null || state.busy) return null;
    emit(state.copyWith(busy: true));
    final error = await actionError(() async {
      final order = await _cancel(id);
      if (!isClosed) emit(state.copyWith(order: order));
      return null;
    }, fallback: 'No se pudo cancelar la orden. Intenta de nuevo.');
    if (!isClosed) emit(state.copyWith(busy: false));
    return error;
  }
}

/// Una línea del formulario: producto, cantidad y costo pactado.
class PurchaseFormLine extends Equatable {
  const PurchaseFormLine({
    required this.productId,
    required this.productName,
    required this.unit,
    required this.quantity,
    required this.unitCost,
  });

  final String productId;
  final String productName;

  /// Abreviatura de la unidad (und, kg, L…).
  final String unit;
  final double quantity;
  final int unitCost;

  int get total => (quantity * unitCost).round();

  PurchaseFormLine copyWith({double? quantity, int? unitCost}) =>
      PurchaseFormLine(
        productId: productId,
        productName: productName,
        unit: unit,
        quantity: quantity ?? this.quantity,
        unitCost: unitCost ?? this.unitCost,
      );

  @override
  List<Object?> get props => [productId, productName, unit, quantity, unitCost];
}

final class PurchaseOrderFormState extends Equatable {
  const PurchaseOrderFormState({
    this.load = PurchaseLoad.loading,
    this.products = const [],
    this.suppliers = const [],
    this.lines = const [],
    this.supplierId,
    this.expectedAt,
    this.note = '',
    this.editingNumber,
    this.saving = false,
  });

  final PurchaseLoad load;

  /// Productos activos que se pueden pedir.
  final List<Product> products;
  final List<Supplier> suppliers;
  final List<PurchaseFormLine> lines;
  final String? supplierId;
  final DateTime? expectedAt;
  final String note;

  /// Número de la orden que se edita; `null` si es nueva.
  final int? editingNumber;
  final bool saving;

  int get total => lines.fold(0, (sum, l) => sum + l.total);

  bool get canSave =>
      !saving &&
      lines.isNotEmpty &&
      lines.every((l) => l.quantity > 0 && l.unitCost >= 0);

  PurchaseOrderFormState copyWith({
    PurchaseLoad? load,
    List<Product>? products,
    List<Supplier>? suppliers,
    List<PurchaseFormLine>? lines,
    String? Function()? supplierId,
    DateTime? Function()? expectedAt,
    String? note,
    int? editingNumber,
    bool? saving,
  }) => PurchaseOrderFormState(
    load: load ?? this.load,
    products: products ?? this.products,
    suppliers: suppliers ?? this.suppliers,
    lines: lines ?? this.lines,
    supplierId: supplierId == null ? this.supplierId : supplierId(),
    expectedAt: expectedAt == null ? this.expectedAt : expectedAt(),
    note: note ?? this.note,
    editingNumber: editingNumber ?? this.editingNumber,
    saving: saving ?? this.saving,
  );

  @override
  List<Object?> get props => [
    load,
    products,
    suppliers,
    lines,
    supplierId,
    expectedAt,
    note,
    editingNumber,
    saving,
  ];
}

/// Formulario de una orden de compra: nueva, desde las sugerencias o edición.
class PurchaseOrderFormCubit extends Cubit<PurchaseOrderFormState> {
  PurchaseOrderFormCubit({
    required GetInventory getInventory,
    required GetSuppliers getSuppliers,
    required GetPurchaseOrder getOrder,
    required GetPurchaseSuggestions getSuggestions,
    required SavePurchaseOrder saveOrder,
  }) : _inventory = getInventory,
       _suppliers = getSuppliers,
       _getOrder = getOrder,
       _getSuggestions = getSuggestions,
       _saveOrder = saveOrder,
       super(const PurchaseOrderFormState());

  final GetInventory _inventory;
  final GetSuppliers _suppliers;
  final GetPurchaseOrder _getOrder;
  final GetPurchaseSuggestions _getSuggestions;
  final SavePurchaseOrder _saveOrder;

  String? _editingId;

  /// Orden nueva; con [fromSuggestions] arranca con los productos bajo su
  /// mínimo y la cantidad sugerida.
  Future<void> startNew({bool fromSuggestions = false}) =>
      _load(fromSuggestions: fromSuggestions);

  /// Edita una orden pendiente.
  Future<void> startEditing(String orderId) => _load(orderId: orderId);

  Future<void> _load({String? orderId, bool fromSuggestions = false}) async {
    _editingId = orderId;
    try {
      final results = await Future.wait<Object?>([
        _inventory(const NoParams()),
        _suppliers(false),
        if (orderId != null) _getOrder(orderId),
        if (fromSuggestions) _getSuggestions(const NoParams()),
      ]);
      if (isClosed) return;
      final products = [
        for (final p in (results[0]! as InventoryOverview).items)
          if (p.isActive) p,
      ];
      final suppliers = results[1]! as List<Supplier>;
      if (orderId != null) {
        final order = results[2]! as PurchaseOrder;
        emit(
          PurchaseOrderFormState(
            load: PurchaseLoad.ready,
            products: products,
            suppliers: suppliers,
            lines: [
              for (final i in order.items)
                PurchaseFormLine(
                  productId: i.productId,
                  productName: i.productName,
                  unit: i.unit.abbreviation,
                  quantity: i.quantity,
                  unitCost: i.unitCost,
                ),
            ],
            supplierId: order.supplierId,
            expectedAt: order.expectedAt,
            note: order.note ?? '',
            editingNumber: order.number,
          ),
        );
        return;
      }
      final suggestions = fromSuggestions
          ? results[2]! as List<PurchaseSuggestion>
          : const <PurchaseSuggestion>[];
      emit(
        PurchaseOrderFormState(
          load: PurchaseLoad.ready,
          products: products,
          suppliers: suppliers,
          lines: [
            for (final s in suggestions)
              PurchaseFormLine(
                productId: s.productId,
                productName: s.productName,
                unit: s.unit.abbreviation,
                quantity: s.suggestedQuantity,
                unitCost: s.unitCost ?? 0,
              ),
          ],
          // Si todos vienen del mismo proveedor, ya queda elegido.
          supplierId: _commonSupplier(suggestions, suppliers),
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(load: PurchaseLoad.failure));
    }
  }

  static String? _commonSupplier(
    List<PurchaseSuggestion> suggestions,
    List<Supplier> suppliers,
  ) {
    final ids = {for (final s in suggestions) s.supplierId};
    final id = ids.length == 1 ? ids.first : null;
    return suppliers.any((s) => s.id == id) ? id : null;
  }

  /// Agrega un producto (cantidad 1 y su costo promedio no se conoce aquí).
  void addProduct(Product product, {int unitCost = 0}) {
    if (state.lines.any((l) => l.productId == product.id)) return;
    emit(
      state.copyWith(
        lines: [
          ...state.lines,
          PurchaseFormLine(
            productId: product.id,
            productName: product.name,
            unit: product.unit.abbreviation,
            quantity: 1,
            unitCost: unitCost,
          ),
        ],
      ),
    );
  }

  void removeLine(String productId) => emit(
    state.copyWith(
      lines: [
        for (final l in state.lines)
          if (l.productId != productId) l,
      ],
    ),
  );

  void setQuantity(String productId, double quantity) => emit(
    state.copyWith(
      lines: [
        for (final l in state.lines)
          if (l.productId == productId) l.copyWith(quantity: quantity) else l,
      ],
    ),
  );

  void setUnitCost(String productId, int unitCost) => emit(
    state.copyWith(
      lines: [
        for (final l in state.lines)
          if (l.productId == productId) l.copyWith(unitCost: unitCost) else l,
      ],
    ),
  );

  void setSupplier(String? id) => emit(state.copyWith(supplierId: () => id));

  void setExpectedAt(DateTime? date) =>
      emit(state.copyWith(expectedAt: () => date));

  void setNote(String note) => emit(state.copyWith(note: note));

  /// Guarda la orden. Devuelve el error o la orden guardada.
  Future<({String? error, PurchaseOrder? order})> save() async {
    if (state.saving) return (error: null, order: null);
    emit(state.copyWith(saving: true));
    PurchaseOrder? saved;
    final error = await actionError(() async {
      saved = await _saveOrder((
        id: _editingId,
        supplierId: state.supplierId,
        expectedAt: state.expectedAt,
        note: state.note,
        lines: [
          for (final l in state.lines)
            (
              productId: l.productId,
              quantity: l.quantity,
              unitCost: l.unitCost,
            ),
        ],
      ));
      return null;
    }, fallback: 'No se pudo guardar la orden. Intenta de nuevo.');
    if (!isClosed) emit(state.copyWith(saving: false));
    return (error: error, order: saved);
  }
}
