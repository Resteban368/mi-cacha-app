import '../../../../core/usecase/usecase.dart';
import '../entities/cash_register.dart';
import '../entities/cash_session.dart';
import '../entities/cash_shift.dart';
import '../entities/employee.dart';
import '../repositories/cash_registers_repository.dart';

void _checkCredentials(EmployeeCredentials who) {
  if (!Employee.documentPattern.hasMatch(who.documentId.trim())) {
    throw ArgumentError('Escribe la cédula del cajero (solo números).');
  }
  if (!Employee.pinPattern.hasMatch(who.pin)) {
    throw ArgumentError('El PIN tiene entre 4 y 6 dígitos.');
  }
}

String _registerName(String name) {
  final text = name.trim();
  if (text.isEmpty) throw ArgumentError('Escribe el nombre de la caja.');
  if (text.length > CashRegister.maxName) {
    throw ArgumentError(
      'El nombre admite hasta ${CashRegister.maxName} caracteres.',
    );
  }
  return text;
}

class GetCashRegisters implements UseCase<List<CashRegister>, NoParams> {
  const GetCashRegisters(this._repository);

  final CashRegistersRepository _repository;

  @override
  Future<List<CashRegister>> call(NoParams _) => _repository.registers();
}

class GetCashRegisterCurrent implements UseCase<CashRegisterCurrent, String> {
  const GetCashRegisterCurrent(this._repository);

  final CashRegistersRepository _repository;

  @override
  Future<CashRegisterCurrent> call(String registerId) =>
      _repository.current(registerId);
}

/// Caja nueva (sin `id`) o renombrada.
typedef CashRegisterDraft = ({String? id, String name});

class SaveCashRegister implements UseCase<CashRegister, CashRegisterDraft> {
  const SaveCashRegister(this._repository);

  final CashRegistersRepository _repository;

  @override
  Future<CashRegister> call(CashRegisterDraft draft) {
    final name = _registerName(draft.name);
    return switch (draft.id) {
      final id? => _repository.updateRegister(id, name: name),
      null => _repository.createRegister(name),
    };
  }
}

typedef CashRegisterActiveParams = ({String id, bool isActive});

class SetCashRegisterActive
    implements UseCase<CashRegister, CashRegisterActiveParams> {
  const SetCashRegisterActive(this._repository);

  final CashRegistersRepository _repository;

  @override
  Future<CashRegister> call(CashRegisterActiveParams params) =>
      _repository.updateRegister(params.id, isActive: params.isActive);
}

typedef OpenShiftParams = ({
  String registerId,
  EmployeeCredentials who,
  int? openingCash,
  String? note,
});

/// Abre la caja (con base) o retoma el turno que otro cajero entregó.
class OpenCashShift implements UseCase<CashShift, OpenShiftParams> {
  const OpenCashShift(this._repository);

  final CashRegistersRepository _repository;

  @override
  Future<CashShift> call(OpenShiftParams params) {
    _checkCredentials(params.who);
    if ((params.openingCash ?? 0) < 0) {
      throw ArgumentError('La base no puede ser negativa.');
    }
    return _repository.openShift(
      registerId: params.registerId,
      credentials: params.who,
      openingCash: params.openingCash,
      note: params.note,
    );
  }
}

typedef CloseShiftParams = ({
  String registerId,
  EmployeeCredentials who,
  int countedCash,
  CashShiftCloseType closeType,
  String? note,
});

/// Entrega el turno (parcial) o cierra la caja (final) con el arqueo.
class CloseCashShift implements UseCase<CashShift, CloseShiftParams> {
  const CloseCashShift(this._repository);

  final CashRegistersRepository _repository;

  @override
  Future<CashShift> call(CloseShiftParams params) {
    _checkCredentials(params.who);
    if (params.countedCash < 0) {
      throw ArgumentError('El efectivo contado no puede ser negativo.');
    }
    return _repository.closeShift(
      registerId: params.registerId,
      credentials: params.who,
      countedCash: params.countedCash,
      closeType: params.closeType,
      note: params.note,
    );
  }
}

typedef RegisterHistoryParams = ({String? registerId, int page, int pageSize});

class GetCashRegisterHistory
    implements
        UseCase<
          ({List<CashRegisterSession> items, int total}),
          RegisterHistoryParams
        > {
  const GetCashRegisterHistory(this._repository);

  final CashRegistersRepository _repository;

  @override
  Future<({List<CashRegisterSession> items, int total})> call(
    RegisterHistoryParams params,
  ) => _repository.history(
    registerId: params.registerId,
    page: params.page,
    pageSize: params.pageSize,
  );
}

typedef ShiftExpenseParams = ({
  String registerId,
  EmployeeCredentials who,
  String supplierId,
  int amount,
  String method,
  String concept,
});

class AddShiftExpense implements UseCase<CashExpense, ShiftExpenseParams> {
  const AddShiftExpense(this._repository);

  final CashRegistersRepository _repository;

  @override
  Future<CashExpense> call(ShiftExpenseParams params) {
    _checkCredentials(params.who);
    if (params.amount <= 0) throw ArgumentError('Escribe el valor del pago.');
    if (params.concept.trim().length < 2) {
      throw ArgumentError('Escribe qué se pagó.');
    }
    return _repository.addExpense(
      registerId: params.registerId,
      credentials: params.who,
      supplierId: params.supplierId,
      amount: params.amount,
      method: params.method,
      concept: params.concept,
    );
  }
}

typedef ShiftMovementParams = ({
  String registerId,

  /// Cajero con su PIN; `null` = el administrador (solo puede hacer retiros:
  /// la recogida de dinero).
  EmployeeCredentials? who,
  CashMovementType type,
  int amount,
  String reason,
});

class AddShiftMovement implements UseCase<CashMovement, ShiftMovementParams> {
  const AddShiftMovement(this._repository);

  final CashRegistersRepository _repository;

  @override
  Future<CashMovement> call(ShiftMovementParams params) {
    final who = params.who;
    if (who == null) {
      if (params.type != CashMovementType.retiro) {
        throw ArgumentError('El administrador solo puede registrar retiros.');
      }
    } else {
      _checkCredentials(who);
    }
    if (params.amount <= 0) throw ArgumentError('Escribe el valor.');
    if (params.reason.trim().length < 2) {
      throw ArgumentError('Escribe el motivo.');
    }
    return _repository.addMovement(
      registerId: params.registerId,
      credentials: who,
      type: params.type,
      amount: params.amount,
      reason: params.reason,
    );
  }
}

typedef VoidShiftEntryParams = ({String id, String reason});

class VoidShiftExpense implements UseCase<CashExpense, VoidShiftEntryParams> {
  const VoidShiftExpense(this._repository);

  final CashRegistersRepository _repository;

  @override
  Future<CashExpense> call(VoidShiftEntryParams params) {
    if (params.reason.trim().length < 3) {
      throw ArgumentError('Escribe el motivo.');
    }
    return _repository.voidExpense(params.id, params.reason);
  }
}

class VoidShiftMovement implements UseCase<CashMovement, VoidShiftEntryParams> {
  const VoidShiftMovement(this._repository);

  final CashRegistersRepository _repository;

  @override
  Future<CashMovement> call(VoidShiftEntryParams params) {
    if (params.reason.trim().length < 3) {
      throw ArgumentError('Escribe el motivo.');
    }
    return _repository.voidMovement(params.id, params.reason);
  }
}
