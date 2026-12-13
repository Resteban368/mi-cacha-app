import '../entities/cash_register.dart';
import '../entities/cash_session.dart';
import '../entities/cash_shift.dart';
import '../entities/employee.dart';

abstract interface class CashRegistersRepository {
  /// Cajas del negocio. Vacía = el negocio usa la caja única de siempre.
  Future<List<CashRegister>> registers();

  Future<CashRegister> createRegister(String name);

  Future<CashRegister> updateRegister(
    String id, {
    String? name,
    bool? isActive,
  });

  /// Turno en curso de la caja, con lo cobrado hasta ahora.
  Future<CashRegisterCurrent> current(String registerId);

  /// Abre la caja con [openingCash] o, si alguien entregó el turno, lo
  /// retoma (entonces la base es lo que contó el turno anterior).
  Future<CashShift> openShift({
    required String registerId,
    required EmployeeCredentials credentials,
    int? openingCash,
    String? note,
  });

  Future<CashShift> closeShift({
    required String registerId,
    required EmployeeCredentials credentials,
    required int countedCash,
    required CashShiftCloseType closeType,
    String? note,
  });

  /// Cierres anteriores (de una caja o de todas), más recientes primero.
  Future<({List<CashRegisterSession> items, int total})> history({
    String? registerId,
    required int page,
    required int pageSize,
  });

  Future<CashExpense> addExpense({
    required String registerId,
    required EmployeeCredentials credentials,
    required String supplierId,
    required int amount,
    required String method,
    required String concept,
  });

  Future<CashExpense> voidExpense(String id, String reason);

  /// Sin [credentials] la recogida la registra el administrador (solo retiro).
  Future<CashMovement> addMovement({
    required String registerId,
    EmployeeCredentials? credentials,
    required CashMovementType type,
    required int amount,
    required String reason,
  });

  Future<CashMovement> voidMovement(String id, String reason);
}
