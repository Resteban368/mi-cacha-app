import '../../../../core/usecase/usecase.dart';
import '../entities/employee.dart';
import '../repositories/employees_repository.dart';

class GetEmployees implements UseCase<List<Employee>, NoParams> {
  const GetEmployees(this._repository);

  final EmployeesRepository _repository;

  @override
  Future<List<Employee>> call(NoParams _) => _repository.employees();
}

/// Cajero nuevo (sin `id`) o editado. Al editar, un [pin] vacío deja el
/// actual.
typedef EmployeeDraft = ({
  String? id,
  String name,
  String documentId,
  String pin,
});

/// Valida y guarda un cajero.
class SaveEmployee implements UseCase<Employee, EmployeeDraft> {
  const SaveEmployee(this._repository);

  final EmployeesRepository _repository;

  @override
  Future<Employee> call(EmployeeDraft draft) {
    final name = draft.name.trim();
    final pin = draft.pin.trim();
    if (name.length < 2) throw ArgumentError('Escribe el nombre del cajero.');
    if (name.length > Employee.maxName) {
      throw ArgumentError(
        'El nombre admite hasta ${Employee.maxName} caracteres.',
      );
    }
    final id = draft.id;
    if (id != null) {
      if (pin.isNotEmpty && !Employee.pinPattern.hasMatch(pin)) {
        throw ArgumentError('El PIN debe tener entre 4 y 6 dígitos.');
      }
      return _repository.update(id, name: name, pin: pin.isEmpty ? null : pin);
    }
    if (!Employee.documentPattern.hasMatch(draft.documentId.trim())) {
      throw ArgumentError(
        'La cédula debe tener solo números (5 a 15 dígitos).',
      );
    }
    if (!Employee.pinPattern.hasMatch(pin)) {
      throw ArgumentError('El PIN debe tener entre 4 y 6 dígitos.');
    }
    return _repository.create(
      name: name,
      documentId: draft.documentId.trim(),
      pin: pin,
    );
  }
}

typedef EmployeeActiveParams = ({String id, bool isActive});

class SetEmployeeActive implements UseCase<Employee, EmployeeActiveParams> {
  const SetEmployeeActive(this._repository);

  final EmployeesRepository _repository;

  @override
  Future<Employee> call(EmployeeActiveParams params) =>
      _repository.update(params.id, isActive: params.isActive);
}
