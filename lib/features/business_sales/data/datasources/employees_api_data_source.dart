import 'package:dio/dio.dart';

import '../../../../core/network/api_exception.dart';
import '../../domain/entities/employee.dart';
import '../../domain/repositories/employees_repository.dart';

/// Cajeros del negocio en la API (`/business/employees`).
class EmployeesApiDataSource implements EmployeesRepository {
  const EmployeesApiDataSource(this._dio);

  final Dio _dio;

  static const _path = '/business/employees';

  @override
  Future<List<Employee>> employees() async {
    final response = await apiCall(() => _dio.get<List<dynamic>>(_path));
    return [
      for (final item in response.data ?? const [])
        employeeFromJson(item as Map<String, dynamic>),
    ];
  }

  @override
  Future<Employee> create({
    required String name,
    required String documentId,
    required String pin,
  }) async {
    final response = await apiCall(
      () => _dio.post<Map<String, dynamic>>(
        _path,
        data: {
          'name': name.trim(),
          'documentId': documentId.trim(),
          'pin': pin,
        },
      ),
    );
    return employeeFromJson(response.data!);
  }

  @override
  Future<Employee> update(
    String id, {
    String? name,
    String? pin,
    bool? isActive,
  }) async {
    final response = await apiCall(
      () => _dio.patch<Map<String, dynamic>>(
        '$_path/$id',
        data: {'name': ?name?.trim(), 'pin': ?pin, 'isActive': ?isActive},
      ),
    );
    return employeeFromJson(response.data!);
  }

  static Employee employeeFromJson(Map<String, dynamic> json) => Employee(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    documentId: json['documentId'] as String? ?? '',
    isActive: json['isActive'] as bool? ?? true,
  );
}
