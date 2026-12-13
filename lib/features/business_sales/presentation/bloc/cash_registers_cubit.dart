import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/session/active_cash_register.dart';
import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/cash_register.dart';
import '../../domain/entities/cash_session.dart';
import '../../domain/entities/cash_shift.dart';
import '../../domain/entities/employee.dart';
import '../../domain/repositories/cash_repository.dart';
import '../../domain/usecases/cash_registers_usecases.dart';
import '../../domain/usecases/cash_usecases.dart';
import 'action_error.dart';

enum RegistersLoad { loading, ready, failure }

final class CashRegistersState extends Equatable {
  const CashRegistersState({
    this.load = RegistersLoad.loading,
    this.registers = const [],
    this.currents = const {},
    this.selectedId,
  });

  final RegistersLoad load;

  /// Todas las cajas (activas e inactivas). Vacía = caja única de siempre.
  final List<CashRegister> registers;

  /// Estado en vivo de cada caja activa, por `id`: cada pestaña lee la suya.
  final Map<String, CashRegisterCurrent> currents;

  /// Pestaña elegida: a esa caja van los cobros de este dispositivo.
  final String? selectedId;

  /// El negocio trabaja con cajas y cajeros.
  bool get usesRegisters => registers.isNotEmpty;

  List<CashRegister> get active => [
    for (final r in registers)
      if (r.isActive) r,
  ];

  CashRegisterCurrent? get selected =>
      selectedId == null ? null : currents[selectedId];

  /// Cajas abiertas (con cajero en turno o esperando relevo).
  List<CashRegisterCurrent> get open => [
    for (final r in active) ?currents[r.id],
  ].where((c) => c.activeShift != null || c.waitingForPickup).toList();

  CashRegistersState copyWith({
    RegistersLoad? load,
    List<CashRegister>? registers,
    Map<String, CashRegisterCurrent>? currents,
    String? selectedId,
  }) => CashRegistersState(
    load: load ?? this.load,
    registers: registers ?? this.registers,
    currents: currents ?? this.currents,
    selectedId: selectedId ?? this.selectedId,
  );

  @override
  List<Object?> get props => [load, registers, currents, selectedId];
}

/// Cajas con cajero: una pestaña por caja con su turno en vivo; abrir,
/// entregar, cerrar, pagos y movimientos piden la cédula y el PIN.
class CashRegistersCubit extends Cubit<CashRegistersState> {
  CashRegistersCubit({
    required GetCashRegisters getRegisters,
    required GetCashRegisterCurrent getCurrent,
    required SaveCashRegister saveRegister,
    required SetCashRegisterActive setRegisterActive,
    required OpenCashShift openShift,
    required CloseCashShift closeShift,
    required GetCashRegisterHistory getHistory,
    required AddShiftExpense addExpense,
    required VoidShiftExpense voidExpense,
    required AddShiftMovement addMovement,
    required VoidShiftMovement voidMovement,
    required ActiveCashRegister activeRegister,
    GetSuppliers? getSuppliers,
    SaveSupplier? saveSupplier,
  }) : _getRegisters = getRegisters,
       _getCurrent = getCurrent,
       _saveRegister = saveRegister,
       _setRegisterActive = setRegisterActive,
       _openShift = openShift,
       _closeShift = closeShift,
       _history = getHistory,
       _addExpense = addExpense,
       _voidExpense = voidExpense,
       _addMovement = addMovement,
       _voidMovement = voidMovement,
       _active = activeRegister,
       _getSuppliers = getSuppliers,
       _saveSupplier = saveSupplier,
       super(const CashRegistersState());

  final GetCashRegisters _getRegisters;
  final GetCashRegisterCurrent _getCurrent;
  final SaveCashRegister _saveRegister;
  final SetCashRegisterActive _setRegisterActive;
  final OpenCashShift _openShift;
  final CloseCashShift _closeShift;
  final GetCashRegisterHistory _history;
  final AddShiftExpense _addExpense;
  final VoidShiftExpense _voidExpense;
  final AddShiftMovement _addMovement;
  final VoidShiftMovement _voidMovement;
  final ActiveCashRegister _active;
  final GetSuppliers? _getSuppliers;
  final SaveSupplier? _saveSupplier;

  static const historyPageSize = 20;

  /// Lista de cajas y el turno en vivo de cada una activa.
  Future<void> load() async {
    try {
      final registers = await _getRegisters(const NoParams());
      final active = [
        for (final r in registers)
          if (r.isActive) r,
      ];
      final currents = await Future.wait([
        for (final r in active) _getCurrent(r.id),
      ]);
      if (isClosed) return;
      final byId = {for (final c in currents) c.register.id: c};
      emit(
        CashRegistersState(
          load: RegistersLoad.ready,
          registers: registers,
          currents: byId,
          selectedId: _pickSelected(active, byId),
        ),
      );
      _syncActive();
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(load: RegistersLoad.failure));
    }
  }

  /// La pestaña de antes si sigue activa; si no, la que ya cobraba en este
  /// dispositivo, la primera con turno o la primera caja.
  String? _pickSelected(
    List<CashRegister> active,
    Map<String, CashRegisterCurrent> currents,
  ) {
    bool valid(String? id) => id != null && currents.containsKey(id);
    if (valid(state.selectedId)) return state.selectedId;
    if (valid(_active.id)) return _active.id;
    for (final r in active) {
      if (currents[r.id]?.canCharge ?? false) return r.id;
    }
    return active.firstOrNull?.id;
  }

  /// Los cobros de este dispositivo van a la pestaña elegida si está
  /// abierta; si no, la API decide (con una sola abierta, la detecta).
  void _syncActive() {
    final selected = state.selected;
    final isOpen =
        selected != null &&
        (selected.activeShift != null || selected.waitingForPickup);
    _active.id = isOpen ? selected.register.id : null;
  }

  void select(String registerId) {
    if (registerId == state.selectedId) return;
    emit(state.copyWith(selectedId: registerId));
    _syncActive();
  }

  /// Vuelve a leer el turno de una caja.
  Future<void> refresh(String registerId) async {
    try {
      final current = await _getCurrent(registerId);
      if (isClosed) return;
      emit(state.copyWith(currents: {...state.currents, registerId: current}));
      _syncActive();
    } catch (_) {
      // Se queda con lo último que se leyó; el usuario puede recargar.
    }
  }

  /// Abre la caja con [openingCash] o retoma un turno entregado.
  Future<String?> openShift(
    String registerId,
    EmployeeCredentials who, {
    int? openingCash,
    String? note,
  }) => _then(
    registerId,
    () => _openShift((
      registerId: registerId,
      who: who,
      openingCash: openingCash,
      note: note,
    )),
  );

  /// Entrega o cierra el turno. Devuelve el turno cerrado o el error.
  Future<({CashShift? closed, String? error})> closeShift(
    String registerId,
    EmployeeCredentials who, {
    required int countedCash,
    required CashShiftCloseType closeType,
    String? note,
  }) async {
    CashShift? closed;
    final error = await _then(
      registerId,
      () async => closed = await _closeShift((
        registerId: registerId,
        who: who,
        countedCash: countedCash,
        closeType: closeType,
        note: note,
      )),
    );
    return (closed: closed, error: error);
  }

  Future<String?> addExpense(
    String registerId,
    EmployeeCredentials who,
    CashExpenseParams params,
  ) => _then(
    registerId,
    () => _addExpense((
      registerId: registerId,
      who: who,
      supplierId: params.supplierId,
      amount: params.amount,
      method: params.method,
      concept: params.concept,
    )),
  );

  Future<String?> addMovement(
    String registerId,
    EmployeeCredentials? who,
    CashMovementParams params,
  ) => _then(
    registerId,
    () => _addMovement((
      registerId: registerId,
      who: who,
      type: params.type,
      amount: params.amount,
      reason: params.reason,
    )),
  );

  Future<String?> voidExpense(String registerId, String id, String reason) =>
      _then(registerId, () => _voidExpense((id: id, reason: reason)));

  Future<String?> voidMovement(String registerId, String id, String reason) =>
      _then(registerId, () => _voidMovement((id: id, reason: reason)));

  Future<({List<CashRegisterSession> items, int total})> history(
    int page, {
    String? registerId,
  }) =>
      _history((registerId: registerId, page: page, pageSize: historyPageSize));

  /// Crea o renombra una caja. Devuelve el error, o `null`.
  Future<String?> saveRegister(CashRegisterDraft draft) async {
    final error = await actionError(() => _saveRegister(draft));
    if (error == null) await load();
    return error;
  }

  Future<String?> setRegisterActive(
    CashRegister register,
    bool isActive,
  ) async {
    final error = await actionError(
      () => _setRegisterActive((id: register.id, isActive: isActive)),
    );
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
    final error = await actionError(() async => created = await save(draft));
    return (supplier: created, error: error);
  }

  /// Ejecuta [request] y, si salió bien, recarga esa caja (y la lista, por
  /// si cambió si está abierta).
  Future<String?> _then(
    String registerId,
    Future<Object?> Function() request,
  ) async {
    final error = await actionError(request);
    if (error == null && !isClosed) await load();
    return error;
  }
}
