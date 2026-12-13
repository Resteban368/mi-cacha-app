import 'package:dio/dio.dart';

import '../../../../core/network/api_exception.dart';
import '../../domain/entities/cash_register.dart';
import '../../domain/entities/cash_session.dart';
import '../../domain/entities/cash_shift.dart';
import '../../domain/entities/employee.dart';
import '../../domain/repositories/cash_registers_repository.dart';
import 'cash_api_data_source.dart';

/// Cajas con cajero en la API (`/business/cash-registers`).
class CashRegistersApiDataSource implements CashRegistersRepository {
  const CashRegistersApiDataSource(this._dio);

  final Dio _dio;

  static const _path = '/business/cash-registers';

  static Map<String, Object> _who(EmployeeCredentials c) => {
    'documentId': c.documentId.trim(),
    'pin': c.pin,
  };

  static String? _text(String? value) {
    final t = value?.trim();
    return t == null || t.isEmpty ? null : t;
  }

  @override
  Future<List<CashRegister>> registers() async {
    final response = await apiCall(() => _dio.get<List<dynamic>>(_path));
    return [
      for (final item in response.data ?? const [])
        registerFromJson(item as Map<String, dynamic>),
    ];
  }

  @override
  Future<CashRegister> createRegister(String name) async {
    final response = await apiCall(
      () => _dio.post<Map<String, dynamic>>(_path, data: {'name': name.trim()}),
    );
    return registerFromJson(response.data!);
  }

  @override
  Future<CashRegister> updateRegister(
    String id, {
    String? name,
    bool? isActive,
  }) async {
    final response = await apiCall(
      () => _dio.patch<Map<String, dynamic>>(
        '$_path/$id',
        data: {'name': ?name?.trim(), 'isActive': ?isActive},
      ),
    );
    return registerFromJson(response.data!);
  }

  @override
  Future<CashRegisterCurrent> current(String registerId) async {
    final response = await apiCall(
      () => _dio.get<Map<String, dynamic>>('$_path/$registerId/current'),
    );
    final json = response.data ?? const {};
    return CashRegisterCurrent(
      register: registerFromJson(json['register'] as Map<String, dynamic>),
      activeShift: switch (json['activeShift']) {
        final Map<String, dynamic> s => shiftFromJson(s),
        _ => null,
      },
      waitingForPickup: json['waitingForPickup'] as bool? ?? false,
    );
  }

  @override
  Future<CashShift> openShift({
    required String registerId,
    required EmployeeCredentials credentials,
    int? openingCash,
    String? note,
  }) async {
    final response = await apiCall(
      () => _dio.post<Map<String, dynamic>>(
        '$_path/shifts/open',
        data: {
          ..._who(credentials),
          'registerId': registerId,
          'openingCash': ?openingCash,
          'note': ?_text(note),
        },
      ),
    );
    return shiftFromJson(response.data!);
  }

  @override
  Future<CashShift> closeShift({
    required String registerId,
    required EmployeeCredentials credentials,
    required int countedCash,
    required CashShiftCloseType closeType,
    String? note,
  }) async {
    final response = await apiCall(
      () => _dio.post<Map<String, dynamic>>(
        '$_path/shifts/close',
        data: {
          ..._who(credentials),
          'registerId': registerId,
          'countedCash': countedCash,
          'closeType': closeType.apiCode,
          'note': ?_text(note),
        },
      ),
    );
    return shiftFromJson(response.data!);
  }

  @override
  Future<({List<CashRegisterSession> items, int total})> history({
    String? registerId,
    required int page,
    required int pageSize,
  }) async {
    final response = await apiCall(
      () => _dio.get<Map<String, dynamic>>(
        '$_path/sessions',
        queryParameters: {
          'registerId': ?registerId,
          'page': page,
          'pageSize': pageSize,
        },
      ),
    );
    final json = response.data ?? const {};
    return (
      items: [
        for (final item in (json['items'] as List<dynamic>? ?? const []))
          sessionFromJson(item as Map<String, dynamic>),
      ],
      total: (json['total'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<CashExpense> addExpense({
    required String registerId,
    required EmployeeCredentials credentials,
    required String supplierId,
    required int amount,
    required String method,
    required String concept,
  }) async {
    final response = await apiCall(
      () => _dio.post<Map<String, dynamic>>(
        '$_path/expenses',
        data: {
          ..._who(credentials),
          'registerId': registerId,
          'supplierId': supplierId,
          'amount': amount,
          'method': method,
          'concept': concept.trim(),
        },
      ),
    );
    return CashApiDataSource.expenseFromJson(response.data!);
  }

  @override
  Future<CashExpense> voidExpense(String id, String reason) async {
    final response = await apiCall(
      () => _dio.post<Map<String, dynamic>>(
        '$_path/expenses/$id/void',
        data: {'reason': reason.trim()},
      ),
    );
    return CashApiDataSource.expenseFromJson(response.data!);
  }

  @override
  Future<CashMovement> addMovement({
    required String registerId,
    EmployeeCredentials? credentials,
    required CashMovementType type,
    required int amount,
    required String reason,
  }) async {
    final response = await apiCall(
      () => _dio.post<Map<String, dynamic>>(
        '$_path/movements',
        data: {
          if (credentials != null) ..._who(credentials),
          'registerId': registerId,
          'type': type.apiCode,
          'amount': amount,
          'reason': reason.trim(),
        },
      ),
    );
    return CashApiDataSource.movementFromJson(response.data!);
  }

  @override
  Future<CashMovement> voidMovement(String id, String reason) async {
    final response = await apiCall(
      () => _dio.post<Map<String, dynamic>>(
        '$_path/movements/$id/void',
        data: {'reason': reason.trim()},
      ),
    );
    return CashApiDataSource.movementFromJson(response.data!);
  }

  static int _money(Object? value) => (value as num? ?? 0).round();

  static DateTime? _date(Object? value) =>
      value is String ? DateTime.parse(value).toLocal() : null;

  static CashRegister registerFromJson(Map<String, dynamic> json) =>
      CashRegister(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        isActive: json['isActive'] as bool? ?? true,
        open: json['open'] as bool? ?? false,
      );

  static CashShift shiftFromJson(Map<String, dynamic> json) => CashShift(
    id: json['id'] as String,
    sessionId: json['sessionId'] as String? ?? '',
    registerId: json['registerId'] as String? ?? '',
    registerName: json['registerName'] as String? ?? '',
    employeeName: json['employeeName'] as String? ?? '',
    openingCash: _money(json['openingCash']),
    openedAt: _date(json['openedAt'])!,
    closedAt: _date(json['closedAt']),
    closeType: CashShiftCloseType.fromApi(json['closeType'] as String?),
    note: json['note'] as String?,
    methods: [
      for (final m in (json['methods'] as List<dynamic>? ?? const []))
        if (m case final Map<String, dynamic> m)
          CashMethodTotal(
            code: m['code'] as String? ?? '',
            name: m['name'] as String? ?? '',
            count: (m['count'] as num?)?.toInt() ?? 0,
            amount: _money(m['amount']),
          ),
    ],
    collected: _money(json['collected']),
    expectedCash: _money(json['expectedCash']),
    countedCash: json['countedCash'] == null
        ? null
        : _money(json['countedCash']),
    difference: json['difference'] == null ? null : _money(json['difference']),
    expenses: [
      for (final e in (json['expenses'] as List<dynamic>? ?? const []))
        if (e case final Map<String, dynamic> e)
          CashApiDataSource.expenseFromJson(e),
    ],
    expensesTotal: _money(json['expensesTotal']),
    cashExpensesTotal: _money(json['cashExpensesTotal']),
    movements: [
      for (final m in (json['movements'] as List<dynamic>? ?? const []))
        if (m case final Map<String, dynamic> m)
          CashApiDataSource.movementFromJson(m),
    ],
    cashInTotal: _money(json['cashInTotal']),
    cashOutTotal: _money(json['cashOutTotal']),
  );

  static CashRegisterSession sessionFromJson(Map<String, dynamic> json) =>
      CashRegisterSession(
        id: json['id'] as String,
        registerId: json['registerId'] as String? ?? '',
        registerName: json['registerName'] as String? ?? '',
        openedAt: _date(json['openedAt'])!,
        closedAt: _date(json['closedAt']),
        shifts: [
          for (final s in (json['shifts'] as List<dynamic>? ?? const []))
            if (s case final Map<String, dynamic> s) shiftFromJson(s),
        ],
      );
}
