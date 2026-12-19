import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/cash_session.dart';
import '../../domain/repositories/cash_repository.dart';
import '../../domain/usecases/cash_usecases.dart';

enum CashLoad { loading, ready, failure }

final class CashState extends Equatable {
  const CashState({
    this.load = CashLoad.loading,
    this.status = const CashStatus(),
  });

  final CashLoad load;
  final CashStatus status;

  CashSession? get session => status.session;
  bool get isOpen => status.session != null;

  CashState copyWith({CashLoad? load, CashStatus? status}) =>
      CashState(load: load ?? this.load, status: status ?? this.status);

  @override
  List<Object?> get props => [load, status];
}

/// Caja del negocio: abrir con base, ver lo cobrado y cerrar con arqueo.
class CashCubit extends Cubit<CashState> {
  CashCubit({
    required GetCashStatus getStatus,
    required OpenCash openCash,
    required CloseCash closeCash,
    CutCash? cutCash,
    required GetCashHistory getHistory,
    DownloadCashReport? downloadReport,
    AddCashExpense? addExpense,
    VoidCashExpense? voidExpense,
    GetSuppliers? getSuppliers,
    SaveSupplier? saveSupplier,
    AddCashMovement? addMovement,
    VoidCashMovement? voidMovement,
  }) : _getStatus = getStatus,
       _open = openCash,
       _close = closeCash,
       _cut = cutCash,
       _history = getHistory,
       _downloadReport = downloadReport,
       _addExpense = addExpense,
       _voidExpense = voidExpense,
       _getSuppliers = getSuppliers,
       _saveSupplier = saveSupplier,
       _addMovement = addMovement,
       _voidMovement = voidMovement,
       super(const CashState());

  final GetCashStatus _getStatus;
  final OpenCash _open;
  final CloseCash _close;
  final CutCash? _cut;
  final GetCashHistory _history;
  final DownloadCashReport? _downloadReport;
  final AddCashExpense? _addExpense;
  final VoidCashExpense? _voidExpense;
  final GetSuppliers? _getSuppliers;
  final SaveSupplier? _saveSupplier;
  final AddCashMovement? _addMovement;
  final VoidCashMovement? _voidMovement;

  /// Ingreso o retiro de efectivo. Devuelve el error, o `null`.
  Future<String?> addMovement(CashMovementParams params) async {
    final add = _addMovement;
    if (add == null) return 'No disponible.';
    final error = await _message(() => add(params));
    if (error == null) await load();
    return error;
  }

  Future<String?> voidMovement(String id, String reason) async {
    final cancel = _voidMovement;
    if (cancel == null) return 'No disponible.';
    final error = await _message(() => cancel((id: id, reason: reason)));
    if (error == null) await load();
    return error;
  }

  /// Pago a un proveedor en la caja abierta. Devuelve el error, o `null`.
  Future<String?> addExpense(CashExpenseParams params) async {
    final add = _addExpense;
    if (add == null) return 'No disponible.';
    final error = await _message(() => add(params));
    if (error == null) await load();
    return error;
  }

  Future<String?> voidExpense(String id, String reason) async {
    final cancel = _voidExpense;
    if (cancel == null) return 'No disponible.';
    final error = await _message(() => cancel((id: id, reason: reason)));
    if (error == null) await load();
    return error;
  }

  /// Proveedores activos para elegir en un pago.
  Future<List<Supplier>> activeSuppliers() async =>
      await _getSuppliers?.call(false) ?? const [];

  /// Registra un proveedor desde el pago. Devuelve el creado o el error.
  Future<({Supplier? supplier, String? error})> createSupplier(
    SupplierDraft draft,
  ) async {
    final save = _saveSupplier;
    if (save == null) return (supplier: null, error: 'No disponible.');
    Supplier? created;
    final error = await _message(() async => created = await save(draft));
    return (supplier: created, error: error);
  }

  static const historyPageSize = 20;

  Future<void> load() async {
    try {
      final status = await _getStatus(const NoParams());
      if (isClosed) return;
      emit(state.copyWith(load: CashLoad.ready, status: status));
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(load: CashLoad.failure));
    }
  }

  /// Devuelve el error para mostrar, o `null` si se abrió.
  Future<String?> openCash(int openingCash, {String? note}) async {
    final error = await _guard(() => _open((amount: openingCash, note: note)));
    if (error == null) await load();
    return error;
  }

  /// Corte parcial con el efectivo contado: la caja sigue abierta. Devuelve
  /// el corte o el error.
  Future<({CashCut? cut, String? error})> cutCash(
    int countedCash, {
    String? note,
  }) async {
    final cut = _cut;
    if (cut == null) return (cut: null, error: 'No disponible.');
    CashCut? made;
    final error = await _message(
      () async => made = await cut((amount: countedCash, note: note)),
    );
    if (error == null) await load();
    return (cut: made, error: error);
  }

  /// Cierra con el efectivo contado. Devuelve el cierre o el error.
  Future<({CashSession? closed, String? error})> closeCash(
    int countedCash, {
    String? note,
  }) async {
    CashSession? closed;
    final error = await _guard(() async {
      closed = await _close((amount: countedCash, note: note));
      return closed!;
    });
    if (error == null) await load();
    return (closed: closed, error: error);
  }

  Future<({List<CashSession> items, int total})> history(int page) =>
      _history((page: page, pageSize: historyPageSize));

  /// PDF de uno o varios cierres del historial. Devuelve el archivo o el error.
  Future<({CashReportFile? file, String? error})> report(
    List<String> sessionIds,
  ) async {
    final download = _downloadReport;
    if (download == null) {
      return (file: null, error: 'El informe no está disponible.');
    }
    CashReportFile? file;
    final error = await _message(
      () async => file = await download((ids: sessionIds, shifts: false)),
    );
    return (file: file, error: error);
  }

  Future<String?> _guard(Future<CashSession> Function() request) =>
      _message(request);

  /// Ejecuta [request] y traduce el error a un mensaje para el usuario.
  Future<String?> _message(Future<Object?> Function() request) async {
    try {
      await request();
      return null;
    } on ArgumentError catch (error) {
      return '${error.message}';
    } on ApiException catch (error) {
      return switch (error.kind) {
        ApiErrorKind.network =>
          'Sin conexión. Revisa tu internet e intenta de nuevo.',
        ApiErrorKind.forbidden ||
        ApiErrorKind.conflict ||
        ApiErrorKind.badRequest =>
          error.message ?? 'No se pudo completar. Intenta de nuevo.',
        _ => 'No se pudo completar. Intenta de nuevo.',
      };
    } catch (_) {
      return 'No se pudo completar. Intenta de nuevo.';
    }
  }
}
