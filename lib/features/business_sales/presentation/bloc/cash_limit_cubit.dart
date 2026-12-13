import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/cash_limit.dart';
import '../../domain/usecases/cash_limit_usecases.dart';
import 'action_error.dart';

final class CashLimitState extends Equatable {
  const CashLimitState({this.limit = const CashLimit(), this.loaded = false});

  final CashLimit limit;

  /// Ya se leyó de la API (antes de eso no se avisa nada).
  final bool loaded;

  @override
  List<Object?> get props => [limit, loaded];
}

/// Tope de efectivo del negocio: lo lee y lo guarda. La comparación con el
/// efectivo de cada caja la hace [CashLimit.levelFor] con el efectivo esperado
/// que ya trae la pantalla de caja.
class CashLimitCubit extends Cubit<CashLimitState> {
  CashLimitCubit({
    required GetCashLimit getLimit,
    required SaveCashLimit saveLimit,
  }) : _get = getLimit,
       _save = saveLimit,
       super(const CashLimitState());

  final GetCashLimit _get;
  final SaveCashLimit _save;

  /// Si falla se queda sin aviso (el tope igual lo hace cumplir la API).
  Future<void> load() async {
    CashLimit? limit;
    final error = await actionError(
      () async => limit = await _get(const NoParams()),
      fallback: 'No pudimos cargar el tope de caja.',
    );
    if (isClosed || error != null || limit == null) return;
    emit(CashLimitState(limit: limit!, loaded: true));
  }

  /// Devuelve el error para mostrar, o `null` si se guardó.
  Future<String?> save(CashLimit value) async {
    CashLimit? saved;
    final error = await actionError(
      () async => saved = await _save(value),
      fallback: 'No pudimos guardar el tope. Intenta de nuevo.',
    );
    if (isClosed) return error;
    if (error == null && saved != null) {
      emit(CashLimitState(limit: saved!, loaded: true));
    }
    return error;
  }
}
