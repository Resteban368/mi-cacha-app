import '../entities/employee.dart';

abstract interface class EmployeesRepository {
  /// Todos los cajeros (activos e inactivos), por nombre.
  Future<List<Employee>> employees();

  Future<Employee> create({
    required String name,
    required String documentId,
    required String pin,
  });

  /// Cambia el nombre, el PIN o si está activo (lo que no sea `null`).
  Future<Employee> update(
    String id, {
    String? name,
    String? pin,
    bool? isActive,
  });
}
