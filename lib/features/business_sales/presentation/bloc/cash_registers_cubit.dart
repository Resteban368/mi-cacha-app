import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/session/active_cash_register.dart';
import '../../../../core/session/device_cash_register.dart';
import '../../../../core/session/shift_identities.dart';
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
    this.deviceRegisterId,
    this.identities = const {},
  });

  final RegistersLoad load;

  /// Todas las cajas (activas e inactivas). Vacía = caja única de siempre.
  final List<CashRegister> registers;

  /// Estado en vivo de cada caja activa, por `id`: cada pestaña lee la suya.
  final Map<String, CashRegisterCurrent> currents;

  /// Pestaña elegida: a esa caja van los cobros de este dispositivo.
  final String? selectedId;

  /// Caja asignada a este equipo: sus cobros van siempre a ella.
  final String? deviceRegisterId;

  /// Cajero identificado en cada caja (nombre por `id` de caja): mientras
  /// lo esté, los pagos e ingresos no piden el PIN otra vez.
  final Map<String, String> identities;

  /// El negocio trabaja con cajas y cajeros.
  bool get usesRegisters => registers.isNotEmpty;

  List<CashRegister> get active => [
    for (final r in registers)
      if (r.isActive) r,
  ];

  CashRegisterCurrent? get selected =>
      selectedId == null ? null : currents[selectedId];

  /// La caja asignada a este equipo, si sigue activa.
  CashRegisterCurrent? get device =>
      deviceRegisterId == null ? null : currents[deviceRegisterId];

  /// Cajas abiertas (con cajero en turno o esperando relevo).
  List<CashRegisterCurrent> get open => [
    for (final r in active) ?currents[r.id],
  ].where((c) => c.activeShift != null || c.waitingForPickup).toList();

  CashRegistersState copyWith({
    RegistersLoad? load,
    List<CashRegister>? registers,
    Map<String, CashRegisterCurrent>? currents,
    String? selectedId,
    String? Function()? deviceRegisterId,
    Map<String, String>? identities,
  }) => CashRegistersState(
    load: load ?? this.load,
    registers: registers ?? this.registers,
    currents: currents ?? this.currents,
    selectedId: selectedId ?? this.selectedId,
    deviceRegisterId: deviceRegisterId == null
        ? this.deviceRegisterId
        : deviceRegisterId(),
    identities: identities ?? this.identities,
  );

  @override
  List<Object?> get props => [
    load,
    registers,
    currents,
    selectedId,
    deviceRegisterId,
    identities,
  ];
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
    DownloadCashReport? downloadReport,
    required AddShiftExpense addExpense,
    required VoidShiftExpense voidExpense,
    required AddShiftMovement addMovement,
    required VoidShiftMovement voidMovement,
    required ActiveCashRegister activeRegister,
    ShiftIdentities? identities,
    DeviceCashRegister? deviceRegister,
    GetSuppliers? getSuppliers,
    SaveSupplier? saveSupplier,
  }) : _getRegisters = getRegisters,
       _getCurrent = getCurrent,
       _saveRegister = saveRegister,
       _setRegisterActive = setRegisterActive,
       _openShift = openShift,
       _closeShift = closeShift,
       _history = getHistory,
       _downloadReport = downloadReport,
       _addExpense = addExpense,
       _voidExpense = voidExpense,
       _addMovement = addMovement,
       _voidMovement = voidMovement,
       _active = activeRegister,
       _identities = identities ?? ShiftIdentities(),
       _device = deviceRegister,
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
  final DownloadCashReport? _downloadReport;
  final AddShiftExpense _addExpense;
  final VoidShiftExpense _voidExpense;
  final AddShiftMovement _addMovement;
  final VoidShiftMovement _voidMovement;
  final ActiveCashRegister _active;
  final ShiftIdentities _identities;
  final DeviceCashRegister? _device;
  final GetSuppliers? _getSuppliers;

  var _deviceLoaded = false;
  final SaveSupplier? _saveSupplier;

  static const historyPageSize = 20;

  /// PDF de uno o varios turnos del historial. Devuelve el archivo o el error.
  Future<({CashReportFile? file, String? error})> report(
    List<String> shiftIds,
  ) async {
    final download = _downloadReport;
    if (download == null) {
      return (file: null, error: 'El informe no está disponible.');
    }
    CashReportFile? file;
    final error = await actionError(
      () async => file = await download((ids: shiftIds, shifts: true)),
    );
    return (file: file, error: error);
  }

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
      final deviceId = _deviceLoaded
          ? state.deviceRegisterId
          : await _device?.read();
      _deviceLoaded = true;
      if (isClosed) return;
      final byId = {for (final c in currents) c.register.id: c};
      emit(
        CashRegistersState(
          load: RegistersLoad.ready,
          registers: registers,
          currents: byId,
          selectedId: _pickSelected(active, byId, deviceId),
          deviceRegisterId: deviceId,
          identities: _liveIdentities(byId),
        ),
      );
      _syncActive();
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(load: RegistersLoad.failure));
    }
  }

  /// La pestaña de antes si sigue activa; si no, la caja de este equipo, la
  /// que ya cobraba aquí, la primera con turno o la primera caja.
  String? _pickSelected(
    List<CashRegister> active,
    Map<String, CashRegisterCurrent> currents,
    String? deviceId,
  ) {
    bool valid(String? id) => id != null && currents.containsKey(id);
    if (valid(state.selectedId)) return state.selectedId;
    if (valid(deviceId)) return deviceId;
    if (valid(_active.id)) return _active.id;
    for (final r in active) {
      if (currents[r.id]?.canCharge ?? false) return r.id;
    }
    return active.firstOrNull?.id;
  }

  static bool _isOpen(CashRegisterCurrent? c) =>
      c != null && (c.activeShift != null || c.waitingForPickup);

  /// Los cobros de este dispositivo van a su caja asignada si está abierta
  /// (si está cerrada, la API decide: no se desvían a otra por su cuenta); sin
  /// caja asignada, a la pestaña elegida si está abierta; si no, la API
  /// decide (con una sola abierta, la detecta).
  void _syncActive() {
    final device = state.device;
    final selected = state.selected;
    _active.id = device != null
        ? (_isOpen(device) ? device.register.id : null)
        : _isOpen(selected)
        ? selected!.register.id
        : null;
  }

  /// Asigna [registerId] a este equipo (`null` la quita).
  Future<void> assignToDevice(String? registerId) async {
    emit(state.copyWith(deviceRegisterId: () => registerId));
    _syncActive();
    await _device?.write(registerId);
  }

  // ---------- Identidad del cajero (en memoria) ----------

  /// Cajeros identificados que siguen vigentes, con su nombre.
  Map<String, String> _liveIdentities(Map<String, CashRegisterCurrent> byId) =>
      {for (final id in byId.keys) id: ?_identities.nameOf(id)};

  /// Con quién se identificó [registerId]; `null` si hay que pedir el PIN.
  ShiftCredentials? identity(String registerId) {
    final who = _identities.who(registerId);
    if (who == null && state.identities.containsKey(registerId)) {
      emit(
        state.copyWith(identities: {...state.identities}..remove(registerId)),
      );
    }
    return who;
  }

  void _remember(String registerId, ShiftCredentials who, String? name) {
    _identities.remember(
      registerId,
      who,
      name: name ?? state.currents[registerId]?.activeShift?.employeeName,
    );
    emit(state.copyWith(identities: _liveIdentities(state.currents)));
  }

  /// Olvida al cajero de [registerId]: la próxima acción pide el PIN.
  void forgetIdentity(String registerId) {
    _identities.forget(registerId);
    emit(state.copyWith(identities: {...state.identities}..remove(registerId)));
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
    remember: who,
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
      forget: true,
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
    remember: who,
    authFailureForgets: true,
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
    remember: who,
    authFailureForgets: who != null,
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
  ///
  /// [remember]: tras salir bien, esa cédula y PIN quedan identificados en la
  /// caja. [forget]: tras salir bien, se olvida al cajero (entregó o cerró).
  /// [authFailureForgets]: si la API rechaza el PIN, se olvida al cajero.
  Future<String?> _then(
    String registerId,
    Future<Object?> Function() request, {
    ShiftCredentials? remember,
    bool forget = false,
    bool authFailureForgets = false,
  }) async {
    final error = await actionError(() async {
      try {
        return await request();
      } on ApiException catch (e) {
        if (authFailureForgets &&
            (e.kind == ApiErrorKind.unauthorized ||
                e.kind == ApiErrorKind.forbidden)) {
          forgetIdentity(registerId);
        }
        rethrow;
      }
    });
    if (error != null || isClosed) return error;
    await load();
    if (isClosed) return error;
    if (forget) {
      forgetIdentity(registerId);
    } else if (remember != null) {
      _remember(registerId, remember, null);
    }
    return error;
  }
}
