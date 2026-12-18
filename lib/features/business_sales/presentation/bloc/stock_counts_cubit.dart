import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/inventory.dart';
import '../../domain/entities/stock_count.dart';
import '../../domain/usecases/stock_count_usecases.dart';
import 'action_error.dart';

enum StockCountsLoad { loading, ready, failure }

final class StockCountsState extends Equatable {
  const StockCountsState({
    this.load = StockCountsLoad.loading,
    this.items = const [],
    this.total = 0,
  });

  final StockCountsLoad load;
  final List<StockCount> items;
  final int total;

  /// El conteo abierto (solo puede haber uno por negocio).
  StockCount? get open {
    for (final count in items) {
      if (count.isOpen) return count;
    }
    return null;
  }

  @override
  List<Object?> get props => [load, items, total];
}

/// Historial de conteos físicos e inicio de uno nuevo.
class StockCountsCubit extends Cubit<StockCountsState> {
  StockCountsCubit({
    required GetStockCounts getCounts,
    required StartStockCount startCount,
  }) : _get = getCounts,
       _start = startCount,
       super(const StockCountsState());

  final GetStockCounts _get;
  final StartStockCount _start;

  static const pageSize = 50;

  Future<void> load() async {
    try {
      final page = await _get((status: null, page: 1, pageSize: pageSize));
      if (isClosed) return;
      emit(
        StockCountsState(
          load: StockCountsLoad.ready,
          items: page.items,
          total: page.total,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(
        StockCountsState(
          load: StockCountsLoad.failure,
          items: state.items,
          total: state.total,
        ),
      );
    }
  }

  /// Abre un conteo; devuelve el error para mostrar o el conteo creado.
  Future<({String? error, StockCount? count})> start({
    String? name,
    String? note,
  }) async {
    StockCount? created;
    final error = await actionError(() async {
      created = await _start((name: name, note: note));
      return null;
    }, fallback: 'No se pudo iniciar el conteo. Intenta de nuevo.');
    if (error == null) await load();
    return (error: error, count: created);
  }
}

enum StockCountFilter { all, pending, differences }

final class StockCountState extends Equatable {
  const StockCountState({
    this.load = StockCountsLoad.loading,
    this.count,
    this.drafts = const {},
    this.query = '',
    this.filter = StockCountFilter.all,
    this.busy = false,
  });

  final StockCountsLoad load;
  final StockCount? count;

  /// Lo escrito y todavía sin guardar: producto → cantidad (`null` = borrada).
  final Map<String, double?> drafts;
  final String query;
  final StockCountFilter filter;

  /// Guardando, aprobando o cancelando.
  final bool busy;

  bool get isDirty => drafts.isNotEmpty;

  /// Lo contado de [item], con lo escrito aún sin guardar.
  double? countedOf(StockCountItem item) => drafts.containsKey(item.productId)
      ? drafts[item.productId]
      : item.countedStock;

  /// Contado − teórico, redondeado a 3 decimales; `null` si no se contó.
  double? differenceOf(StockCountItem item) {
    final counted = countedOf(item);
    if (counted == null) return null;
    return ((counted - item.expectedStock) * 1000).round() / 1000;
  }

  /// Totales recalculados con lo escrito, para verlos al instante.
  StockCountSummary get summary {
    final items = count?.items ?? const <StockCountItem>[];
    var counted = 0;
    var withDifference = 0;
    var shortage = 0.0;
    var surplus = 0.0;
    for (final item in items) {
      final difference = differenceOf(item);
      if (difference == null) continue;
      counted++;
      if (difference == 0) continue;
      withDifference++;
      final value = difference * (item.unitCost ?? 0);
      if (value < 0) {
        shortage -= value;
      } else {
        surplus += value;
      }
    }
    return StockCountSummary(
      products: items.length,
      counted: counted,
      withDifference: withDifference,
      shortageValue: shortage.round(),
      surplusValue: surplus.round(),
    );
  }

  /// Productos que muestra la lista según la búsqueda y el filtro. El filtro
  /// mira lo ya guardado: una fila no desaparece mientras se escribe en ella.
  List<StockCountItem> get visible {
    final text = query.trim().toLowerCase();
    return [
      for (final item in count?.items ?? const <StockCountItem>[])
        if ((text.isEmpty ||
                item.productName.toLowerCase().contains(text) ||
                (item.code?.toLowerCase().contains(text) ?? false)) &&
            switch (filter) {
              StockCountFilter.all => true,
              StockCountFilter.pending => !item.isCounted,
              StockCountFilter.differences =>
                item.isCounted && item.countedStock != item.expectedStock,
            })
          item,
    ];
  }

  StockCountState copyWith({
    StockCountsLoad? load,
    StockCount? count,
    Map<String, double?>? drafts,
    String? query,
    StockCountFilter? filter,
    bool? busy,
  }) => StockCountState(
    load: load ?? this.load,
    count: count ?? this.count,
    drafts: drafts ?? this.drafts,
    query: query ?? this.query,
    filter: filter ?? this.filter,
    busy: busy ?? this.busy,
  );

  @override
  List<Object?> get props => [load, count, drafts, query, filter, busy];
}

/// Un conteo físico: se cuenta producto por producto y se aprueba.
class StockCountCubit extends Cubit<StockCountState> {
  StockCountCubit({
    required GetStockCount getCount,
    required SaveStockCount saveCount,
    required ApproveStockCount approveCount,
    required CancelStockCount cancelCount,
  }) : _get = getCount,
       _save = saveCount,
       _approve = approveCount,
       _cancel = cancelCount,
       super(const StockCountState());

  final GetStockCount _get;
  final SaveStockCount _save;
  final ApproveStockCount _approve;
  final CancelStockCount _cancel;

  String? _id;

  Future<void> load(String id) async {
    _id = id;
    try {
      final count = await _get(id);
      if (isClosed) return;
      emit(
        state.copyWith(
          load: StockCountsLoad.ready,
          count: count,
          drafts: const {},
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(load: StockCountsLoad.failure));
    }
  }

  void search(String query) => emit(state.copyWith(query: query));

  void filter(StockCountFilter filter) => emit(state.copyWith(filter: filter));

  /// Anota lo contado de un producto; `null` lo deja sin contar. Si coincide
  /// con lo ya guardado no queda nada por guardar.
  void setCounted(String productId, double? value) {
    final saved = state.count?.items
        .where((i) => i.productId == productId)
        .firstOrNull
        ?.countedStock;
    final drafts = {...state.drafts};
    if (value == saved) {
      drafts.remove(productId);
    } else {
      drafts[productId] = value;
    }
    emit(state.copyWith(drafts: drafts));
  }

  /// Guarda lo escrito (sin cambiar el stock). `null` si salió bien.
  Future<String?> save() async {
    if (state.busy) return null;
    final id = _id;
    if (id == null) return null;
    if (!state.isDirty) return null;
    emit(state.copyWith(busy: true));
    final error = await actionError(() async {
      final count = await _save((
        id: id,
        lines: [
          for (final e in state.drafts.entries)
            (productId: e.key, countedStock: e.value),
        ],
      ));
      if (!isClosed) {
        emit(state.copyWith(count: count, drafts: const {}));
      }
      return null;
    }, fallback: 'No se pudo guardar el conteo. Intenta de nuevo.');
    if (!isClosed) emit(state.copyWith(busy: false));
    return error;
  }

  /// Guarda lo pendiente y aprueba: las diferencias pasan al stock.
  Future<String?> approve(StockAdjustmentReason reasonType) async {
    if (state.busy) return null;
    final id = _id;
    if (id == null) return null;
    final saveError = await save();
    if (saveError != null) return saveError;
    if (isClosed) return null;
    emit(state.copyWith(busy: true));
    final error = await actionError(() async {
      final count = await _approve((id: id, reasonType: reasonType));
      if (!isClosed) emit(state.copyWith(count: count));
      return null;
    }, fallback: 'No se pudo aprobar el conteo. Intenta de nuevo.');
    if (!isClosed) emit(state.copyWith(busy: false));
    return error;
  }

  /// Cierra el conteo sin cambiar el stock.
  Future<String?> cancel() async {
    if (state.busy) return null;
    final id = _id;
    if (id == null) return null;
    emit(state.copyWith(busy: true));
    final error = await actionError(() async {
      final count = await _cancel(id);
      if (!isClosed) emit(state.copyWith(count: count, drafts: const {}));
      return null;
    }, fallback: 'No se pudo cancelar el conteo. Intenta de nuevo.');
    if (!isClosed) emit(state.copyWith(busy: false));
    return error;
  }
}
