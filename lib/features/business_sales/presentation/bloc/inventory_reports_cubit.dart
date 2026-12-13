import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/inventory.dart';
import '../../domain/usecases/inventory_usecases.dart';
import 'action_error.dart';

enum ReportLoad { loading, ready, failure }

final class InventoryValuationState extends Equatable {
  const InventoryValuationState({
    this.load = ReportLoad.loading,
    this.valuation = const InventoryValuation(),
  });

  final ReportLoad load;
  final InventoryValuation valuation;

  @override
  List<Object?> get props => [load, valuation];
}

/// Valor del inventario actual (a costo y a precio de venta).
class InventoryValuationCubit extends Cubit<InventoryValuationState> {
  InventoryValuationCubit({required GetInventoryValuation getValuation})
    : _get = getValuation,
      super(const InventoryValuationState());

  final GetInventoryValuation _get;

  Future<void> load() async {
    emit(InventoryValuationState(valuation: state.valuation));
    try {
      final valuation = await _get(const NoParams());
      if (isClosed) return;
      emit(
        InventoryValuationState(load: ReportLoad.ready, valuation: valuation),
      );
    } catch (_) {
      if (isClosed) return;
      emit(
        InventoryValuationState(
          load: ReportLoad.failure,
          valuation: state.valuation,
        ),
      );
    }
  }
}

final class InventoryVariationState extends Equatable {
  const InventoryVariationState({
    required this.from,
    required this.to,
    this.productId,
    this.load = ReportLoad.loading,
    this.items = const [],
    this.error,
    this.onlyMoved = true,
    this.products = const [],
  });

  final DateTime from;
  final DateTime to;

  /// Un solo producto, o `null` para todos los que llevan stock.
  final String? productId;
  final ReportLoad load;
  final List<InventoryVariationItem> items;
  final String? error;

  /// Ocultar los productos sin movimientos en el rango.
  final bool onlyMoved;

  /// Productos con control de stock, para filtrar por uno (se llenan con la
  /// primera consulta de todos).
  final List<({String id, String name})> products;

  List<InventoryVariationItem> get visible => onlyMoved
      ? [
          for (final i in items)
            if (i.moved) i,
        ]
      : items;

  InventoryVariationState copyWith({
    DateTime? from,
    DateTime? to,
    String? Function()? productId,
    ReportLoad? load,
    List<InventoryVariationItem>? items,
    String? Function()? error,
    bool? onlyMoved,
    List<({String id, String name})>? products,
  }) => InventoryVariationState(
    from: from ?? this.from,
    to: to ?? this.to,
    productId: productId == null ? this.productId : productId(),
    load: load ?? this.load,
    items: items ?? this.items,
    error: error == null ? this.error : error(),
    onlyMoved: onlyMoved ?? this.onlyMoved,
    products: products ?? this.products,
  );

  @override
  List<Object?> get props => [
    from,
    to,
    productId,
    load,
    items,
    error,
    onlyMoved,
    products,
  ];
}

/// Variación de existencias por producto en un rango (por defecto, lo que
/// va del mes).
class InventoryVariationCubit extends Cubit<InventoryVariationState> {
  InventoryVariationCubit({
    required GetInventoryVariation getVariation,
    DateTime Function() now = DateTime.now,
  }) : _get = getVariation,
       super(_initial(now()));

  final GetInventoryVariation _get;
  int _generation = 0;

  static InventoryVariationState _initial(DateTime now) =>
      InventoryVariationState(
        from: DateTime(now.year, now.month),
        to: DateTime(now.year, now.month, now.day),
      );

  Future<void> load() async {
    // Gana la última: si cambian el rango mientras carga, se descarta la vieja.
    final generation = ++_generation;
    emit(state.copyWith(load: ReportLoad.loading, error: () => null));
    String? message;
    InventoryVariation? result;
    message = await actionError(
      () async => result = await _get((
        from: state.from,
        to: state.to,
        productId: state.productId,
      )),
      fallback: 'No pudimos cargar la variación. Intenta de nuevo.',
    );
    if (isClosed || generation != _generation) return;
    emit(
      message == null
          ? state.copyWith(
              load: ReportLoad.ready,
              items: result!.items,
              products: state.productId == null
                  ? [
                      for (final i in result!.items)
                        (id: i.productId, name: i.productName),
                    ]
                  : null,
            )
          : state.copyWith(load: ReportLoad.failure, error: () => message),
    );
  }

  Future<void> setRange(DateTime from, DateTime to) {
    emit(state.copyWith(from: from, to: to));
    return load();
  }

  Future<void> setProduct(String? productId) {
    emit(state.copyWith(productId: () => productId));
    return load();
  }

  void toggleOnlyMoved() => emit(state.copyWith(onlyMoved: !state.onlyMoved));
}
