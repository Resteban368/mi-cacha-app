import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/usecase/usecase.dart';
import '../../domain/entities/employee.dart';
import '../../domain/usecases/employees_usecases.dart';
import 'action_error.dart';

enum EmployeesLoad { loading, ready, failure }

final class EmployeesState extends Equatable {
  const EmployeesState({
    this.load = EmployeesLoad.loading,
    this.employees = const [],
  });

  final EmployeesLoad load;

  /// Todos (activos e inactivos), por nombre.
  final List<Employee> employees;

  EmployeesState copyWith({EmployeesLoad? load, List<Employee>? employees}) =>
      EmployeesState(
        load: load ?? this.load,
        employees: employees ?? this.employees,
      );

  @override
  List<Object?> get props => [load, employees];
}

/// Cajeros del negocio: registrar, editar (nombre/PIN) y activar/desactivar.
class EmployeesCubit extends Cubit<EmployeesState> {
  EmployeesCubit({
    required GetEmployees getEmployees,
    required SaveEmployee saveEmployee,
    required SetEmployeeActive setEmployeeActive,
  }) : _get = getEmployees,
       _save = saveEmployee,
       _setActive = setEmployeeActive,
       super(const EmployeesState());

  final GetEmployees _get;
  final SaveEmployee _save;
  final SetEmployeeActive _setActive;

  Future<void> load() async {
    emit(state.copyWith(load: EmployeesLoad.loading));
    try {
      final employees = await _get(const NoParams());
      if (isClosed) return;
      emit(state.copyWith(load: EmployeesLoad.ready, employees: employees));
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(load: EmployeesLoad.failure));
    }
  }

  /// Crea o edita. Devuelve el error para mostrar, o `null` si se guardó.
  Future<String?> save(EmployeeDraft draft) => _apply(() => _save(draft));

  Future<String?> setActive(Employee employee, bool isActive) =>
      _apply(() => _setActive((id: employee.id, isActive: isActive)));

  Future<String?> _apply(Future<Employee> Function() request) =>
      actionError(() async {
        final saved = await request();
        if (isClosed) return null;
        final employees = [
          for (final e in state.employees)
            if (e.id != saved.id) e,
          saved,
        ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        emit(state.copyWith(employees: employees));
        return saved;
      }, fallback: 'No se pudo guardar el cajero. Intenta de nuevo.');
}
